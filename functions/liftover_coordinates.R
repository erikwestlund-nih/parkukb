liftover_coordinates <- function(eqtl_data, liftover_path = NULL) {
  #' LiftOver eQTL Coordinates from hg38 to hg19
  #'
  #' Converts genomic coordinates from hg38/GRCh38 to hg19/GRCh37 for matching
  #' with UK Biobank genotype data. Uses bigsnpr::snp_modifyBuild().
  #'
  #' @param eqtl_data Data frame with chr38 and pos38 columns
  #' @param liftover_path Path to UCSC liftOver binary (optional, will check common locations)
  #'
  #' @return Data frame with added chr19 and pos19 columns
  #'
  #' @details
  #' - Requires bigsnpr package
  #' - Requires UCSC liftOver binary (see installation instructions below)
  #' - Handles unmappable variants by setting chr19/pos19 to NA
  #' - Reports conversion statistics
  #' - Expected success rate: 98-99%
  #'
  #' @section Prerequisites:
  #' UCSC liftOver binary must be installed:
  #' - macOS: `brew install ucsc-tools` (Homebrew) or download from UCSC
  #' - Linux: Download from https://hgdownload.cse.ucsc.edu/admin/exe/linux.x86_64/liftOver
  #' - Add to PATH or specify path via config.yml or liftover_path parameter
  #'
  #' @examples
  #' eqtl_lifted <- liftover_coordinates(eqtl_data)
  #' eqtl_lifted <- liftover_coordinates(eqtl_data, liftover_path = "/usr/local/bin/liftOver")

  # Check for required package
  if (!requireNamespace("bigsnpr", quietly = TRUE)) {
    stop("bigsnpr package required. Install with:\n",
         "  install.packages('bigsnpr')")
  }

  # Find liftOver binary
  if (is.null(liftover_path)) {
    # Try config first
    if (requireNamespace("framework", quietly = TRUE)) {
      liftover_path <- tryCatch(
        framework::config("liftover_path", default = NULL),
        error = function(e) NULL
      )
    }

    # Check common locations
    if (is.null(liftover_path)) {
      common_paths <- c(
        Sys.which("liftOver"),
        "/usr/local/bin/liftOver",
        "/opt/homebrew/bin/liftOver",
        file.path(Sys.getenv("HOME"), "bin", "liftOver")
      )

      for (path in common_paths) {
        if (path != "" && file.exists(path)) {
          liftover_path <- path
          break
        }
      }
    }
  }

  # Verify liftOver exists
  if (is.null(liftover_path) || !file.exists(liftover_path)) {
    stop(
      "UCSC liftOver binary not found.\n\n",
      "Installation options:\n",
      "  macOS:  brew install ucsc-tools\n",
      "  Linux:  Download from https://hgdownload.cse.ucsc.edu/admin/exe/linux.x86_64/liftOver\n\n",
      "After installation:\n",
      "  - Add to PATH, or\n",
      "  - Add 'liftover_path: /path/to/liftOver' to config.yml, or\n",
      "  - Pass liftover_path parameter to this function\n\n",
      "Checked locations:\n",
      "  - PATH (Sys.which)\n",
      "  - /usr/local/bin/liftOver\n",
      "  - /opt/homebrew/bin/liftOver\n",
      "  - ~/bin/liftOver"
    )
  }

  cat(sprintf("Using liftOver binary: %s\n", liftover_path))

  # Check required columns
  required_cols <- c("chr38", "pos38", "SNP")
  missing_cols <- setdiff(required_cols, names(eqtl_data))
  if (length(missing_cols) > 0) {
    stop(sprintf("Missing required columns: %s", paste(missing_cols, collapse = ", ")))
  }

  cat("Starting liftOver from hg38 to hg19...\n")
  cat(sprintf("  Input records: %d\n", nrow(eqtl_data)))

  # Extract unique positions for liftover (more efficient)
  unique_vars <- unique(eqtl_data[, c("chr38", "pos38", "SNP")])
  cat(sprintf("  Unique positions: %d\n", nrow(unique_vars)))

  # Prepare data for bigsnpr (needs chr and pos columns)
  # Strip "chr" prefix if present - bigsnpr expects numeric chromosomes
  chr38_clean <- gsub("^chr", "", unique_vars$chr38)

  # Convert sex chromosomes to numeric (X=23, Y=24, MT=26)
  chr38_numeric <- ifelse(chr38_clean == "X", 23,
                   ifelse(chr38_clean == "Y", 24,
                   ifelse(chr38_clean == "MT" | chr38_clean == "M", 26,
                   as.integer(chr38_clean))))

  liftover_input <- data.frame(
    chr = chr38_numeric,
    pos = unique_vars$pos38,
    stringsAsFactors = FALSE
  )

  # Perform liftOver using bigsnpr
  cat("  Performing coordinate conversion...\n")
  cat(sprintf("  Chromosome format: %s -> %s (stripped 'chr' prefix)\n",
              unique_vars$chr38[1], liftover_input$chr[1]))

  lifted_result <- bigsnpr::snp_modifyBuild(
    liftover_input,
    liftOver = liftover_path,
    from = "hg38",
    to = "hg19"
  )

  # Extract successfully lifted coordinates
  # bigsnpr returns the input with modified positions, or NA for unmappable
  # Re-add "chr" prefix to match input format
  # Convert numeric back to chromosome names (23=X, 24=Y, 26=MT)
  chr19_names <- ifelse(is.na(lifted_result$chr), NA_character_,
                 ifelse(lifted_result$chr == 23, "chrX",
                 ifelse(lifted_result$chr == 24, "chrY",
                 ifelse(lifted_result$chr == 26, "chrM",
                 paste0("chr", lifted_result$chr)))))

  lifted <- data.frame(
    SNP = unique_vars$SNP,
    chr19 = chr19_names,
    pos19 = lifted_result$pos,
    stringsAsFactors = FALSE
  )

  n_lifted <- sum(!is.na(lifted$pos19))
  cat(sprintf("  Successfully lifted: %d/%d (%.1f%%)\n",
              n_lifted,
              nrow(unique_vars),
              100 * n_lifted / nrow(unique_vars)))

  # Merge lifted coordinates back to original data
  # Use SNP as the key, keeping all original rows
  result <- merge(
    eqtl_data,
    lifted,
    by = "SNP",
    all.x = TRUE
  )

  # Report final statistics
  n_total <- nrow(result)
  n_lifted_total <- sum(!is.na(result$pos19))
  success_rate <- 100 * n_lifted_total / n_total

  cat(sprintf("\nFinal Results:\n"))
  cat(sprintf("  Total records: %d\n", n_total))
  cat(sprintf("  With hg19 coordinates: %d (%.1f%%)\n", n_lifted_total, success_rate))
  cat(sprintf("  Unmappable: %d (%.1f%%)\n", n_total - n_lifted_total, 100 - success_rate))

  if (success_rate < 95) {
    warning(sprintf("Low liftOver success rate: %.1f%%. Expected >98%%", success_rate))
  }

  cat("\nColumn structure:\n")
  cat("  chr38, pos38 - Original hg38/GRCh38 coordinates\n")
  cat("  chr19, pos19 - Lifted hg19/GRCh37 coordinates (NA if unmappable)\n\n")

  return(result)
}
