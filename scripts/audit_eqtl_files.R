#!/usr/bin/env Rscript
################################################################################
# Audit All eQTL Source Files
#
# Systematically examine every eQTL file to determine:
# 1. File format (column structure)
# 2. Genome build (hg19 vs hg38)
# 3. Data quality (can it be read?)
# 4. Processing strategy needed
#
################################################################################

library(data.table)

EQTL_DIR <- "data/source/private/eqtl_data"

# Get all eQTL files
files <- list.files(EQTL_DIR, pattern = "\\.tsv\\.gz$", full.names = TRUE)

cat("================================================================\n")
cat("eQTL File Audit\n")
cat("================================================================\n\n")
cat(sprintf("Found %d eQTL files\n\n", length(files)))

# Audit results
audit_results <- list()

for (file_path in files) {
  filename <- basename(file_path)
  cat(sprintf("=== %s ===\n", filename))

  result <- list(
    filename = filename,
    file_size_mb = round(file.size(file_path) / 1024^2, 1),
    readable = FALSE,
    columns = NA,
    num_columns = NA,
    has_chr_col = FALSE,
    has_pos_col = FALSE,
    chr_format = NA,
    genome_build = NA,
    sample_chr_values = NA,
    error = NA
  )

  # Try to read first few lines
  tryCatch({
    # Read header and first 2 rows
    dt <- fread(cmd = sprintf("gunzip -c %s | head -10", file_path),
                nrows = 2, header = TRUE)

    result$readable <- TRUE
    result$columns <- paste(names(dt), collapse = ", ")
    result$num_columns <- ncol(dt)

    # Check for chromosome column
    chr_cols <- grep("^(CHR|chr|chromosome)$", names(dt), value = TRUE, ignore.case = TRUE)
    if (length(chr_cols) > 0) {
      result$has_chr_col <- TRUE
      chr_col <- chr_cols[1]

      # Sample chromosome values
      result$sample_chr_values <- paste(unique(dt[[chr_col]]), collapse = ", ")

      # Check format
      first_chr <- as.character(dt[[chr_col]][1])
      if (grepl("^chr", first_chr)) {
        result$chr_format <- "chr-prefix"
      } else {
        result$chr_format <- "numeric"
      }
    }

    # Check for position column
    pos_cols <- grep("^(POS|pos|BP|bp|position)$", names(dt), value = TRUE, ignore.case = TRUE)
    if (length(pos_cols) > 0) {
      result$has_pos_col <- TRUE
    }

    # Infer genome build from column names
    if ("chr38" %in% names(dt) || "pos38" %in% names(dt)) {
      result$genome_build <- "hg38"
    } else if ("chr19" %in% names(dt) || "pos19" %in% names(dt)) {
      result$genome_build <- "hg19"
    } else if (result$has_chr_col && result$has_pos_col) {
      # Need to check position ranges to infer build
      result$genome_build <- "unknown (need coordinate check)"
    }

    cat(sprintf("  Status: READABLE\n"))
    cat(sprintf("  Columns (%d): %s\n", result$num_columns,
                substr(result$columns, 1, 80)))
    cat(sprintf("  Chromosome format: %s\n", result$chr_format))
    cat(sprintf("  Genome build: %s\n", result$genome_build))
    cat(sprintf("  Sample chr values: %s\n", result$sample_chr_values))

  }, error = function(e) {
    result$error <<- as.character(e$message)
    cat(sprintf("  Status: ERROR\n"))
    cat(sprintf("  Error: %s\n", result$error))
  })

  audit_results[[filename]] <- result
  cat("\n")
}

# Create summary table
cat("================================================================\n")
cat("Summary Table\n")
cat("================================================================\n\n")

summary_df <- do.call(rbind, lapply(audit_results, function(r) {
  data.frame(
    file = r$filename,
    size_mb = r$file_size_mb,
    readable = r$readable,
    n_cols = ifelse(is.na(r$num_columns), NA, r$num_columns),
    chr_format = ifelse(is.na(r$chr_format), "N/A", r$chr_format),
    genome = ifelse(is.na(r$genome_build), "N/A", r$genome_build),
    stringsAsFactors = FALSE
  )
}))

summary_df <- summary_df[order(summary_df$file), ]
print(summary_df, row.names = FALSE)

cat("\n")
cat("================================================================\n")
cat("File Groupings\n")
cat("================================================================\n\n")

# Group by format
cat("PsychENCODE brain files (celltype-eqtl-sumstats.*.tsv.gz):\n")
brain_files <- summary_df[grepl("^celltype-eqtl-sumstats", summary_df$file), ]
print(brain_files, row.names = FALSE)
cat("\n")

cat("Immune cell files (*_eqtl_table.tsv.gz):\n")
immune_files <- summary_df[grepl("_eqtl_table\\.tsv\\.gz$", summary_df$file), ]
print(immune_files, row.names = FALSE)
cat("\n")

cat("Other files:\n")
other_files <- summary_df[!grepl("^celltype-eqtl-sumstats", summary_df$file) &
                          !grepl("_eqtl_table\\.tsv\\.gz$", summary_df$file), ]
if (nrow(other_files) > 0) {
  print(other_files, row.names = FALSE)
} else {
  cat("  None\n")
}

cat("\n")
cat("Audit complete.\n")
