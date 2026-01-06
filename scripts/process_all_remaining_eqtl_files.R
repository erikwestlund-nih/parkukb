#!/usr/bin/env Rscript
################################################################################
# Process All Remaining eQTL Files
#
# Handles both brain (PsychENCODE) and immune cell eQTL files:
# - Brain files (hg38): Apply liftOver hg38 -> hg19
# - Immune files (hg19): Reformat only (already correct coordinates)
#
# Generates processing manifest with MD5 hashes for upload to DNAnexus.
################################################################################

library(data.table)

# Add ~/bin to PATH for liftOver
Sys.setenv(PATH = paste0(Sys.getenv("HOME"), "/bin:", Sys.getenv("PATH")))

# Load Framework
library(framework)

# Configuration
EQTL_SOURCE_DIR <- "data/source/private/eqtl_data"
OUTPUT_DIR <- "data/source/public/eqtl_processed"
GENE_LIST_FILE <- "data/source/public/druggable_genome_genes.txt"
MANIFEST_FILE <- file.path(OUTPUT_DIR, "processing_manifest.csv")

# Source required functions
source("functions/liftover_coordinates.R")

# Create output directory
if (!dir.exists(OUTPUT_DIR)) {
  dir.create(OUTPUT_DIR, recursive = TRUE, showWarnings = FALSE)
}

# Load target genes
gene_list <- readLines(GENE_LIST_FILE)
cat(sprintf("Target genes: %d\n\n", length(gene_list)))

# Get all source files (excluding duplicates/corrupted)
all_files <- list.files(EQTL_SOURCE_DIR, pattern = "\\.tsv\\.gz$", full.names = TRUE)
clean_files <- all_files[!grepl("corrupted|IN_QUESTION", basename(all_files), ignore.case = TRUE)]

# Separate brain and immune files
brain_files <- clean_files[grepl("^celltype-eqtl-sumstats\\.", basename(clean_files))]
immune_files <- clean_files[grepl("_eqtl_table\\.tsv\\.gz$", basename(clean_files))]

cat("================================================================\n")
cat("eQTL File Processing\n")
cat("================================================================\n\n")
cat(sprintf("Brain files (PsychENCODE): %d\n", length(brain_files)))
cat(sprintf("Immune files: %d\n", length(immune_files)))
cat(sprintf("Total files to process: %d\n\n", length(brain_files) + length(immune_files)))

# Check for already processed files
existing_manifest <- if (file.exists(MANIFEST_FILE)) {
  load_data(MANIFEST_FILE)
} else {
  data.frame(
    gene = character(),
    cell_type = character(),
    combination = character(),
    local_file_path = character(),
    eqtl_snp_count = integer(),
    md5_hash = character(),
    file_size_bytes = numeric(),
    stringsAsFactors = FALSE
  )
}

cat(sprintf("Already processed: %d gene-cell combinations\n\n", nrow(existing_manifest)))

# Processing results accumulator
all_results <- existing_manifest


################################################################################
# Process Brain Files (PsychENCODE) - Require liftOver hg38 -> hg19
################################################################################

process_brain_file <- function(file_path, gene_list) {

  file_name <- basename(file_path)
  cell_type <- sub(".*\\.([^.]+)\\.tsv\\.gz$", "\\1", file_name)

  cat(sprintf("=== Processing: %s (Brain: %s) ===\n", file_name, cell_type))

  results <- data.frame(
    gene = character(),
    cell_type = character(),
    combination = character(),
    local_file_path = character(),
    eqtl_snp_count = integer(),
    md5_hash = character(),
    file_size_bytes = numeric(),
    stringsAsFactors = FALSE
  )

  tryCatch({
    # Read brain eQTL file
    cat("  Reading file...\n")
    eqtl_data <- fread(file_path, header = TRUE, sep = "\t",
                       stringsAsFactors = FALSE, data.table = FALSE,
                       showProgress = FALSE)

    cat(sprintf("  Loaded %d total records\n", nrow(eqtl_data)))

    # Verify required columns for brain files
    required_cols <- c("gene_symbol", "snps", "chr38", "pos38", "REF", "ALT", "beta", "se", "pvalue")
    missing_cols <- setdiff(required_cols, names(eqtl_data))

    if (length(missing_cols) > 0) {
      stop(sprintf("Missing required columns: %s", paste(missing_cols, collapse = ", ")))
    }

    # Process each gene
    for (gene in gene_list) {

      # Check if already processed
      combo <- paste(gene, cell_type, sep = "_")
      if (combo %in% existing_manifest$combination) {
        cat(sprintf("  %s: Already processed (skipping)\n", combo))
        next
      }

      # Filter to this gene
      gene_data <- eqtl_data[eqtl_data$gene_symbol == gene, ]

      if (nrow(gene_data) == 0) {
        next  # No eQTL data for this gene-cell combination
      }

      # Check for sex chromosomes (bigsnpr liftOver doesn't support them)
      chromosomes <- unique(gene_data$chr38)
      if (any(chromosomes %in% c("chrX", "chrY", "chrM", "chrMT", "X", "Y", "M", "MT"))) {
        cat(sprintf("  %s: SKIPPED (sex chromosome - bigsnpr liftOver not supported)\n", combo))
        next
      }

      cat(sprintf("  %s: %d SNPs (applying liftOver...)\n", combo, nrow(gene_data)))

      # Add SNP column (required by liftover function)
      gene_data$SNP <- gene_data$snps

      # Apply liftOver hg38 -> hg19
      tryCatch({
        gene_data <- liftover_coordinates(gene_data)

        # Count successful lifts
        n_lifted <- sum(!is.na(gene_data$pos19))
        lift_rate <- round(100 * n_lifted / nrow(gene_data), 1)

        cat(sprintf("    LiftOver: %d/%d SNPs (%.1f%%) successful\n",
                    n_lifted, nrow(gene_data), lift_rate))

        if (lift_rate < 95) {
          warning(sprintf("Low liftOver success rate for %s: %.1f%%", combo, lift_rate))
        }

      }, error = function(e) {
        warning(sprintf("LiftOver failed for %s: %s", combo, e$message))
        return(NULL)
      })

      # Skip if liftOver failed
      if (is.null(gene_data)) {
        next
      }

      # Create standardized output columns
      output_data <- data.frame(
        SNP = gene_data$snps,
        CHR = gene_data$chr19,     # hg19 coordinates
        BP = gene_data$pos19,      # hg19 positions
        A1 = gene_data$ALT,        # Effect allele
        A2 = gene_data$REF,        # Reference allele
        BETA = gene_data$beta,
        SE = gene_data$se,
        P = gene_data$pvalue,
        gene_symbol = gene_data$gene_symbol,
        chr38 = gene_data$chr38,   # Original coordinates (for traceability)
        pos38 = gene_data$pos38,
        stringsAsFactors = FALSE
      )

      # Write gene-specific file
      out_file <- file.path(OUTPUT_DIR, sprintf("%s_%s_eqtl.txt", gene, cell_type))
      write.table(output_data, out_file, sep = "\t", row.names = FALSE,
                  quote = FALSE, col.names = TRUE)

      # Compute MD5 hash
      file_hash <- tools::md5sum(out_file)[[1]]

      # Record result
      results <- rbind(results, data.frame(
        gene = gene,
        cell_type = cell_type,
        combination = combo,
        local_file_path = out_file,
        eqtl_snp_count = nrow(output_data),
        md5_hash = file_hash,
        file_size_bytes = file.size(out_file),
        stringsAsFactors = FALSE
      ))
    }

  }, error = function(e) {
    cat(sprintf("  ERROR: %s\n", e$message))
  })

  return(results)
}


################################################################################
# Process Immune Files - Already hg19, Reformat Only
################################################################################

process_immune_file <- function(file_path, gene_list) {

  file_name <- basename(file_path)
  cell_type <- sub("_eqtl_table\\.tsv\\.gz$", "", file_name)

  cat(sprintf("=== Processing: %s (Immune: %s) ===\n", file_name, cell_type))

  results <- data.frame(
    gene = character(),
    cell_type = character(),
    combination = character(),
    local_file_path = character(),
    eqtl_snp_count = integer(),
    md5_hash = character(),
    file_size_bytes = numeric(),
    stringsAsFactors = FALSE
  )

  tryCatch({
    # Read immune eQTL file
    cat("  Reading file...\n")
    eqtl_data <- fread(file_path, header = TRUE, sep = "\t",
                       stringsAsFactors = FALSE, data.table = FALSE,
                       showProgress = FALSE)

    cat(sprintf("  Loaded %d total records\n", nrow(eqtl_data)))

    # Verify required columns for immune files
    required_cols <- c("GENE", "RSID", "CHR", "POS", "A1", "A2")
    missing_cols <- setdiff(required_cols, names(eqtl_data))

    if (length(missing_cols) > 0) {
      stop(sprintf("Missing required columns: %s", paste(missing_cols, collapse = ", ")))
    }

    # Find beta/effect column (varies by file)
    beta_col <- if ("BETA" %in% names(eqtl_data)) {
      "BETA"
    } else if ("SPEARMANS_RHO" %in% names(eqtl_data)) {
      "SPEARMANS_RHO"
    } else {
      warning("No beta/effect column found, using NA")
      NULL
    }

    # Find standard error column
    se_col <- if ("SE" %in% names(eqtl_data)) {
      "SE"
    } else if ("S_STATISTICS" %in% names(eqtl_data)) {
      "S_STATISTICS"
    } else {
      NULL
    }

    # Find p-value column
    pval_col <- if ("P_VALUE" %in% names(eqtl_data)) {
      "P_VALUE"
    } else if ("pvalue" %in% names(eqtl_data)) {
      "pvalue"
    } else {
      NULL
    }

    # Process each gene
    for (gene in gene_list) {

      # Check if already processed
      combo <- paste(gene, cell_type, sep = "_")
      if (combo %in% existing_manifest$combination) {
        cat(sprintf("  %s: Already processed (skipping)\n", combo))
        next
      }

      # Filter to this gene (immune files use GENE column)
      gene_data <- eqtl_data[eqtl_data$GENE == gene, ]

      if (nrow(gene_data) == 0) {
        next  # No eQTL data for this gene-cell combination
      }

      cat(sprintf("  %s: %d SNPs (reformatting, already hg19)\n", combo, nrow(gene_data)))

      # Create standardized output columns
      # Immune files are ALREADY in hg19, so CHR/POS map to chr19/pos19
      output_data <- data.frame(
        SNP = gene_data$RSID,
        CHR = paste0("chr", gene_data$CHR),  # Add "chr" prefix for consistency
        BP = gene_data$POS,                  # Already hg19 positions
        A1 = gene_data$A1,                   # Effect allele
        A2 = gene_data$A2,                   # Reference allele
        BETA = if (!is.null(beta_col)) gene_data[[beta_col]] else NA_real_,
        SE = if (!is.null(se_col)) gene_data[[se_col]] else NA_real_,
        P = if (!is.null(pval_col)) gene_data[[pval_col]] else NA_real_,
        gene_symbol = gene,
        chr19 = paste0("chr", gene_data$CHR),  # Already hg19
        pos19 = gene_data$POS,                 # Already hg19
        stringsAsFactors = FALSE
      )

      # Write gene-specific file
      out_file <- file.path(OUTPUT_DIR, sprintf("%s_%s_eqtl.txt", gene, cell_type))
      write.table(output_data, out_file, sep = "\t", row.names = FALSE,
                  quote = FALSE, col.names = TRUE)

      # Compute MD5 hash
      file_hash <- tools::md5sum(out_file)[[1]]

      # Record result
      results <- rbind(results, data.frame(
        gene = gene,
        cell_type = cell_type,
        combination = combo,
        local_file_path = out_file,
        eqtl_snp_count = nrow(output_data),
        md5_hash = file_hash,
        file_size_bytes = file.size(out_file),
        stringsAsFactors = FALSE
      ))
    }

  }, error = function(e) {
    cat(sprintf("  ERROR: %s\n", e$message))
  })

  return(results)
}


################################################################################
# Main Processing Loop
################################################################################

cat("Processing Brain Files (with liftOver)...\n")
cat("================================================================\n")

for (brain_file in brain_files) {
  brain_results <- process_brain_file(brain_file, gene_list)
  if (nrow(brain_results) > 0) {
    all_results <- rbind(all_results, brain_results)
    save_data(all_results, "eqtl_processing_manifest")
    write.csv(all_results, MANIFEST_FILE, row.names = FALSE, quote = TRUE)
  }
  cat("\n")
}

cat("\nProcessing Immune Files (reformat only)...\n")
cat("================================================================\n")

for (immune_file in immune_files) {
  immune_results <- process_immune_file(immune_file, gene_list)
  if (nrow(immune_results) > 0) {
    all_results <- rbind(all_results, immune_results)
    save_data(all_results, "eqtl_processing_manifest")
    write.csv(all_results, MANIFEST_FILE, row.names = FALSE, quote = TRUE)
  }
  cat("\n")
}


################################################################################
# Final Summary
################################################################################

cat("================================================================\n")
cat("Processing Complete\n")
cat("================================================================\n\n")

cat(sprintf("Total gene-cell combinations: %d\n", nrow(all_results)))
cat(sprintf("Total SNPs across all files: %s\n", format(sum(all_results$eqtl_snp_count), big.mark = ",")))
cat(sprintf("Mean SNPs per combination: %.1f\n", mean(all_results$eqtl_snp_count)))
cat(sprintf("Median SNPs per combination: %d\n", median(all_results$eqtl_snp_count)))
cat(sprintf("\nManifest saved to: %s\n", MANIFEST_FILE))

# Cell type summary
cell_summary <- aggregate(eqtl_snp_count ~ cell_type, data = all_results,
                          FUN = function(x) c(n_genes = length(x), total_snps = sum(x)))
cell_summary <- data.frame(
  cell_type = cell_summary$cell_type,
  n_genes = cell_summary$eqtl_snp_count[, "n_genes"],
  total_snps = cell_summary$eqtl_snp_count[, "total_snps"],
  stringsAsFactors = FALSE
)
cell_summary <- cell_summary[order(-cell_summary$total_snps), ]

cat("\nBy Cell Type:\n")
print(cell_summary, row.names = FALSE)

cat("\nNext steps:\n")
cat("1. Review processing manifest\n")
cat("2. Generate Job 03 manifest (generate_manifest.R)\n")
cat("3. Upload files to DNAnexus with hash verification\n")
