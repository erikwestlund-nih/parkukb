#!/usr/bin/env Rscript
#' Generate Lifted eQTL Files
#'
#' One-time script to process raw PsychENCODE eQTL data:
#' - Converts coordinates from hg38 to hg19 (for UK Biobank compatibility)
#' - Standardizes column names
#' - Writes gene-cell specific files ready for upload
#'
#' Prerequisites:
#' - Raw eQTL data in data/source/private/eqtl_data/
#' - UCSC liftOver binary installed (brew install ucsc-tools)
#' - bigsnpr R package (install.packages('bigsnpr'))
#'
#' Output:
#' - Processed files in data/source/public/eqtl_processed/
#' - These become the "source" data for the pipeline
#'
#' Usage:
#'   Rscript scripts/generate_lifted_eqtl_files.R

library(framework)
scaffold()

# Configuration
RAW_EQTL_DIR <- "data/source/private/eqtl_data"
OUTPUT_DIR <- "data/source/public/eqtl_processed"

# Load genes from file
GENES <- readLines("data/source/public/druggable_genome_genes.txt")
GENES <- GENES[GENES != ""]  # Remove empty lines

# Load cell types from file
cell_types_df <- read.csv("data/source/public/cell_types.csv", stringsAsFactors = FALSE)
CELL_TYPES <- cell_types_df$cell_type

# Verify prerequisites
if (!requireNamespace("bigsnpr", quietly = TRUE)) {
  stop("bigsnpr package required. Install with: install.packages('bigsnpr')")
}

if (!dir.exists(RAW_EQTL_DIR)) {
  stop("Raw eQTL data directory not found: ", RAW_EQTL_DIR)
}

# Create output directory
if (!dir.exists(OUTPUT_DIR)) {
  dir.create(OUTPUT_DIR, recursive = TRUE, showWarnings = FALSE)
  message("Created output directory: ", OUTPUT_DIR)
}

# Load processing functions
source("functions/process_eqtl_data.R")
source("functions/liftover_coordinates.R")

# Process eQTL data
cat("==================================================\n")
cat("Processing eQTL Data with hg38 to hg19 Conversion\n")
cat("==================================================\n\n")

cat("Configuration:\n")
cat(sprintf("  Genes: %d\n", length(GENES)))
cat(sprintf("  Cell types: %d\n", length(CELL_TYPES)))
cat(sprintf("  Expected combinations: %d\n\n", length(GENES) * length(CELL_TYPES)))

# Run processing
results <- process_eqtl_data(
  gene_list = GENES,
  cell_types = CELL_TYPES,
  eqtl_source_dir = RAW_EQTL_DIR,
  output_dir = OUTPUT_DIR,
  compute_hashes = TRUE
)

# Save processing manifest
manifest_path <- file.path(OUTPUT_DIR, "processing_manifest.csv")
write.csv(results, manifest_path, row.names = FALSE)

cat("\n==================================================\n")
cat("Processing Complete\n")
cat("==================================================\n\n")

cat(sprintf("Files created: %d\n", nrow(results)))
cat(sprintf("Total SNPs: %s\n", format(sum(results$eqtl_snp_count), big.mark = ",")))
cat(sprintf("Output directory: %s\n", OUTPUT_DIR))
cat(sprintf("Manifest: %s\n", manifest_path))

cat("\nNext steps:\n")
cat("1. Review liftOver success rates in processing_manifest.csv\n")
cat("2. Upload processed files to shared storage (OneDrive, etc.)\n")
cat("3. Update project manifest to reference processed files\n")
cat("4. Document provenance in README.md\n")
