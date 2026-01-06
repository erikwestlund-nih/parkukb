#!/usr/bin/env Rscript
################################################################################
# Generate Gene-Cell Target Manifest
#
# This script creates the master manifest for Job 03 by combining:
# - Gene coordinates (hg19)
# - Cell type definitions
# - eQTL file locations from DNAnexus
#
# Usage:
#   Rscript jobs/03_curate_target_manifests/generate_manifest.R
#
# Prerequisites:
#   1. Run scripts/catalog_eqtl_files.sh on DNAnexus
#   2. Download eqtl_file_manifest_detailed.csv to data/source/private/
#
################################################################################

# Source functions
source("functions/normalize_chromosome.R")
source("functions/clamp_genomic_window.R")
source("functions/get_gene_coordinates.R")
source("functions/generate_manifest.R")
source("functions/process_eqtl_data.R")

cat("================================================================\n")
cat("Gene-Cell Target Manifest Generation\n")
cat("================================================================\n\n")

# Configuration
WINDOW_KB <- 100
GENOME_BUILD <- "hg19"
DATA_SOURCE <- "PsychENCODE"  # Update if different
VERSION <- "1.0"

# Input files
GENE_COORDS_FILE <- "data/source/public/druggable_genome_coordinates_hg19.csv"
CELL_TYPES_FILE <- "data/source/public/cell_types.csv"
EQTL_PROCESSED_DIR <- "data/source/public/eqtl_processed"  # Processed eQTL files with hg19 coordinates
EQTL_PROCESSING_MANIFEST <- file.path(EQTL_PROCESSED_DIR, "processing_manifest.csv")

# Output files (use VERSION variable)
MANIFEST_OUTPUT <- sprintf("data/final/public/gene_cell_manifest_v%s.csv", VERSION)
SUMMARY_OUTPUT <- sprintf("results/public/manifest_summary_v%s.txt", VERSION)

# v1 combinations file (from config, optional for validation)
# Use framework::config() to load from config.yml if framework is available
V1_COMBINATIONS_FILE <- tryCatch({
  if (requireNamespace("framework", quietly = TRUE)) {
    framework::config("data.v1_reference.gene_cell_combinations.path", default = NULL)
  } else {
    NULL
  }
}, error = function(e) {
  NULL
})

# Load input data
cat("Step 1: Loading Input Data\n")
cat("==========================\n\n")

cat(sprintf("Loading gene coordinates from: %s\n", GENE_COORDS_FILE))
if (!file.exists(GENE_COORDS_FILE)) {
  stop(sprintf("Gene coordinates file not found: %s", GENE_COORDS_FILE))
}
gene_coords <- read.csv(GENE_COORDS_FILE, stringsAsFactors = FALSE)
cat(sprintf("  Loaded %d genes\n", nrow(gene_coords)))
cat(sprintf("  Chromosomes: %s\n", paste(sort(unique(gene_coords$chromosome)), collapse = ", ")))
cat("\n")

cat(sprintf("Loading cell types from: %s\n", CELL_TYPES_FILE))
if (!file.exists(CELL_TYPES_FILE)) {
  stop(sprintf("Cell types file not found: %s", CELL_TYPES_FILE))
}
cell_types <- read.csv(CELL_TYPES_FILE, stringsAsFactors = FALSE)
cat(sprintf("  Loaded %d cell types\n", nrow(cell_types)))
cat(sprintf("  Brain: %d, Immune: %d\n",
    sum(cell_types$category == "brain"),
    sum(cell_types$category == "immune")))
cat("\n")

cat(sprintf("Loading processed eQTL data from: %s\n", EQTL_PROCESSED_DIR))
if (!dir.exists(EQTL_PROCESSED_DIR)) {
  cat("\n")
  cat("ERROR: Processed eQTL directory not found!\n")
  cat("============================================\n")
  cat("Processed eQTL files should be located in:\n")
  cat(sprintf("  %s\n\n", EQTL_PROCESSED_DIR))
  cat("These files contain gene-specific eQTL data with hg19 coordinates.\n")
  cat("Run scripts/generate_lifted_eqtl_files.R first to create them.\n")
  cat("============================================\n")
  stop("Missing processed eQTL directory")
}

# Load processing manifest
cat(sprintf("Loading processing manifest: %s\n", basename(EQTL_PROCESSING_MANIFEST)))
if (!file.exists(EQTL_PROCESSING_MANIFEST)) {
  stop(sprintf("Processing manifest not found: %s", EQTL_PROCESSING_MANIFEST))
}
eqtl_processing_results <- read.csv(EQTL_PROCESSING_MANIFEST, stringsAsFactors = FALSE)
cat(sprintf("  Loaded %d gene-cell combinations\n", nrow(eqtl_processing_results)))
cat(sprintf("  Total SNPs: %s\n", format(sum(eqtl_processing_results$eqtl_snp_count), big.mark = ",")))
cat("\n")

# Step 2 label
cat("Step 2: Processed eQTL Data Summary\n")
cat("====================================\n\n")

cat("Data source: PsychENCODE brain eQTL data\n")
cat("Coordinate system: hg19 (lifted from hg38)\n")
cat(sprintf("Gene-cell combinations: %d\n", nrow(eqtl_processing_results)))
cat(sprintf("Total SNPs across all combinations: %s\n", format(sum(eqtl_processing_results$eqtl_snp_count), big.mark = ",")))
cat("\n")

# Generate manifest
cat("Step 3: Generating Manifest\n")
cat("============================\n\n")

# Create eQTL file mapping from processing results
# Convert processing results to format expected by generate_manifest
eqtl_files <- data.frame(
  gene = eqtl_processing_results$gene,
  cell_type = eqtl_processing_results$cell_type,
  file_id = eqtl_processing_results$local_file_path,
  eqtl_snp_count = eqtl_processing_results$eqtl_snp_count,
  stringsAsFactors = FALSE
)

manifest <- generate_manifest(
  gene_coords = gene_coords,
  cell_types = cell_types,
  eqtl_files = eqtl_files,
  window_kb = WINDOW_KB,
  genome_build = GENOME_BUILD,
  data_source = DATA_SOURCE,
  version = VERSION
)

# Merge in MD5 hashes and local file paths
hash_data <- eqtl_processing_results[, c("gene", "cell_type", "md5_hash", "local_file_path", "file_size_bytes")]
names(hash_data)[names(hash_data) == "local_file_path"] <- "eqtl_local_path"

manifest <- merge(
  manifest,
  hash_data,
  by = c("gene", "cell_type"),
  all.x = TRUE
)

cat("\n")

# Generate summary statistics
cat("Step 4: Summary Statistics\n")
cat("==========================\n\n")

summary_stats <- manifest_summary(manifest)

cat("Overall:\n")
cat("--------\n")
print(summary_stats$overall)
cat("\n")

cat("By Cell Type:\n")
cat("-------------\n")
print(summary_stats$by_cell_type)
cat("\n")

if (!is.null(summary_stats$by_category)) {
  cat("By Category:\n")
  cat("------------\n")
  print(summary_stats$by_category)
  cat("\n")
}

cat("By Chromosome (genes):\n")
cat("----------------------\n")
print(head(summary_stats$by_chromosome, 10))
cat("\n")

if (!is.null(summary_stats$window_clamping)) {
  cat("Window Clamping:\n")
  cat("----------------\n")
  print(summary_stats$window_clamping)
  cat("\n")
}

# Validate against v1
cat("Step 5: Validation vs v1\n")
cat("=========================\n")

if (!is.null(V1_COMBINATIONS_FILE) && file.exists(V1_COMBINATIONS_FILE)) {
  validation <- validate_manifest_vs_v1(
    manifest = manifest,
    v1_combinations = V1_COMBINATIONS_FILE
  )
  cat("\n")
} else {
  if (is.null(V1_COMBINATIONS_FILE)) {
    cat("Note: v1 combinations path not configured\n")
  } else {
    cat(sprintf("Note: v1 combinations file not found: %s\n", V1_COMBINATIONS_FILE))
  }
  cat("Skipping v1 validation (optional)\n\n")
  validation <- NULL
}

# Save manifest
cat("Step 6: Saving Outputs\n")
cat("======================\n\n")

# Create output directories if needed
dir.create(dirname(MANIFEST_OUTPUT), recursive = TRUE, showWarnings = FALSE)
dir.create(dirname(SUMMARY_OUTPUT), recursive = TRUE, showWarnings = FALSE)

# Save manifest
cat(sprintf("Saving manifest to: %s\n", MANIFEST_OUTPUT))
write.csv(manifest, MANIFEST_OUTPUT, row.names = FALSE, quote = TRUE)
cat(sprintf("  Saved %d rows, %d columns\n", nrow(manifest), ncol(manifest)))
cat(sprintf("  File size: %.1f KB\n", file.size(MANIFEST_OUTPUT) / 1024))
cat("\n")

# Create summary report
cat(sprintf("Saving summary report to: %s\n", SUMMARY_OUTPUT))

sink(SUMMARY_OUTPUT)
cat("================================================================================\n")
cat("Gene-Cell Target Manifest Summary Report\n")
cat("================================================================================\n\n")
cat(sprintf("Generated: %s\n", Sys.time()))
cat(sprintf("Version: %s\n", VERSION))
cat(sprintf("Genome Build: %s\n", GENOME_BUILD))
cat(sprintf("Data Source: %s\n", DATA_SOURCE))
cat(sprintf("Window Size: %d kb\n", WINDOW_KB))
cat("\n")

cat("INPUT DATA\n")
cat("----------\n")
cat(sprintf("Genes: %d (from %s)\n", nrow(gene_coords), basename(GENE_COORDS_FILE)))
cat(sprintf("Cell Types: %d (from %s)\n", nrow(cell_types), basename(CELL_TYPES_FILE)))
cat(sprintf("eQTL Combinations: %d (from %s)\n", nrow(eqtl_processing_results), basename(EQTL_PROCESSING_MANIFEST)))
cat(sprintf("  Data source: PsychENCODE brain eQTL (hg19 coordinates)\n"))
cat(sprintf("  Processing: Coordinate liftOver applied (hg38 to hg19)\n"))
cat("\n")

cat("OVERALL STATISTICS\n")
cat("------------------\n")
print(summary_stats$overall)
cat("\n")

cat("BY CELL TYPE\n")
cat("------------\n")
print(summary_stats$by_cell_type, row.names = FALSE)
cat("\n")

if (!is.null(summary_stats$by_category)) {
  cat("BY CATEGORY\n")
  cat("-----------\n")
  print(summary_stats$by_category, row.names = FALSE)
  cat("\n")
}

cat("BY CHROMOSOME (Top 10)\n")
cat("----------------------\n")
print(head(summary_stats$by_chromosome, 10), row.names = FALSE)
cat("\n")

if (!is.null(summary_stats$window_clamping)) {
  cat("WINDOW CLAMPING\n")
  cat("---------------\n")
  print(summary_stats$window_clamping)
  cat("\n")
}

if (!is.null(validation)) {
  cat("VALIDATION VS V1\n")
  cat("----------------\n")
  print(validation$summary, row.names = FALSE)
  cat("\n")
  cat(sprintf("Match Rate: %.1f%%\n", 100 * validation$match_rate))
  cat("\n")

  if (length(validation$only_v1) > 0) {
    cat(sprintf("Only in v1 (%d combinations):\n", length(validation$only_v1)))
    cat(paste("  ", head(validation$only_v1, 20), collapse = "\n"))
    cat("\n")
    if (length(validation$only_v1) > 20) {
      cat(sprintf("  ... and %d more\n", length(validation$only_v1) - 20))
    }
    cat("\n")
  }

  if (length(validation$only_v2) > 0) {
    cat(sprintf("Only in v2 (%d combinations):\n", length(validation$only_v2)))
    cat(paste("  ", head(validation$only_v2, 20), collapse = "\n"))
    cat("\n")
    if (length(validation$only_v2) > 20) {
      cat(sprintf("  ... and %d more\n", length(validation$only_v2) - 20))
    }
    cat("\n")
  }
}

cat("OUTPUT FILES\n")
cat("------------\n")
cat(sprintf("Manifest: %s\n", MANIFEST_OUTPUT))
cat(sprintf("  Rows: %d\n", nrow(manifest)))
cat(sprintf("  Columns: %d\n", ncol(manifest)))
cat(sprintf("  Size: %.1f KB\n", file.size(MANIFEST_OUTPUT) / 1024))
cat("\n")

cat("NEXT STEPS\n")
cat("----------\n")
cat("1. Review summary statistics above\n")
cat("2. Inspect manifest file for accuracy\n")
cat("3. Validate coordinate systems match\n")
cat("4. Register manifest in config.yml data catalog\n")
cat("5. Proceed with Job 04 (SNP extraction)\n")
cat("\n")

cat("================================================================================\n")
sink()

cat(sprintf("  Saved summary report\n"))
cat("\n")

# Final summary
cat("================================================================\n")
cat("Manifest Generation Complete\n")
cat("================================================================\n\n")

cat("Summary:\n")
cat(sprintf("  Total combinations: %d\n", nrow(manifest)))
cat(sprintf("  With eQTL data: %d (%.1f%%)\n",
    sum(!is.na(manifest$eqtl_file_id)),
    100 * sum(!is.na(manifest$eqtl_file_id)) / nrow(manifest)))
cat(sprintf("  Without eQTL data: %d\n", sum(is.na(manifest$eqtl_file_id))))
cat("\n")

cat("Output files:\n")
cat(sprintf("  %s\n", MANIFEST_OUTPUT))
cat(sprintf("  %s\n", SUMMARY_OUTPUT))
cat("\n")

cat("Next: Review outputs and register in config.yml\n")
