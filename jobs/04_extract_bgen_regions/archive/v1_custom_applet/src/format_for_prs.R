#!/usr/bin/env Rscript
################################################################################
# Format Genotypes for PRS Methods
#
# Converts extracted BGEN files to formats required by PRS methods:
# - PRSice2: .bgen + .sample
# - LDpred2: Requires genotype matrix in R
# - Lassosum: PLINK bed/bim/fam format
# - PRS-CS: PLINK bed/bim/fam format
#
# Performs:
# - Allele harmonization (REF/ALT matching)
# - Strand ambiguity resolution
# - Multi-allelic SNP handling
# - SNP ID format standardization
# - Weight file generation
#
# Usage:
#   Rscript format_for_prs.R <extractions_dir> <output_dir>
################################################################################

#' Format genotypes for PRS
#'
#' @param extractions_dir Directory containing extracted .bgen files
#' @param output_dir Directory for formatted output
#' @param manifest Gene-cell manifest with eQTL information
#'
format_for_prs <- function(extractions_dir, output_dir, manifest = NULL) {

  # List all extracted BGEN files
  bgen_files <- list.files(extractions_dir, pattern = "\\.bgen$", full.names = TRUE)

  if (length(bgen_files) == 0) {
    stop("No BGEN files found in ", extractions_dir)
  }

  cat(sprintf("Found %d BGEN files to format\n", length(bgen_files)))

  # Create output directory
  dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)

  # Process each file
  for (bgen_file in bgen_files) {
    basename <- tools::file_path_sans_ext(basename(bgen_file))
    cat(sprintf("\nProcessing %s...\n", basename))

    # For now, BGEN files are already in correct format for some methods
    # Future implementation will add:
    # 1. PLINK conversion for Lassosum/PRS-CS
    # 2. Allele harmonization
    # 3. Weight file generation
    # 4. QC summaries

    cat(sprintf("  BGEN file ready: %s\n", bgen_file))

    # TODO: Implement full formatting pipeline
    # - Convert to PLINK format if needed
    # - Harmonize alleles with eQTL data
    # - Generate weight files
    # - Create QC summaries
  }

  # Generate formatting summary
  summary_file <- file.path(output_dir, "formatting_summary.txt")

  summary_text <- c(
    "================================================================",
    "Genotype Formatting Summary",
    "================================================================",
    "",
    sprintf("Formatting Date: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S UTC")),
    sprintf("Input directory: %s", extractions_dir),
    sprintf("Output directory: %s", output_dir),
    "",
    sprintf("Files processed: %d", length(bgen_files)),
    "",
    "Format status:",
    "  BGEN format: Ready for PRSice2",
    "  PLINK format: TODO (needed for Lassosum, PRS-CS)",
    "  Allele harmonization: TODO",
    "  Weight files: TODO",
    "",
    "Next steps:",
    "  1. Implement PLINK conversion",
    "  2. Implement allele harmonization",
    "  3. Generate weight files from eQTL data",
    "  4. Validate SNP matching",
    "",
    "================================================================"
  )

  writeLines(summary_text, summary_file)
  cat(paste(summary_text, collapse = "\n"))
  cat("\n")

  invisible(NULL)
}

# Main execution
if (!interactive()) {
  args <- commandArgs(trailingOnly = TRUE)

  if (length(args) < 2) {
    cat("Usage: Rscript format_for_prs.R <extractions_dir> <output_dir> [manifest_file]\n")
    cat("\n")
    cat("Example:\n")
    cat("  Rscript format_for_prs.R extractions/ formatted/ manifest.csv\n")
    quit(status = 1)
  }

  extractions_dir <- args[1]
  output_dir <- args[2]
  manifest_file <- if (length(args) >= 3) args[3] else NULL

  # Load manifest if provided
  manifest <- if (!is.null(manifest_file)) {
    suppressPackageStartupMessages(library(readr))
    readr::read_csv(manifest_file, show_col_types = FALSE)
  } else {
    NULL
  }

  # Format genotypes
  format_for_prs(extractions_dir, output_dir, manifest)
}
