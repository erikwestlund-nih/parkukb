#!/usr/bin/env Rscript
################################################################################
# Build Extraction Commands for Chromosome
#
# Generates bgenix extraction commands for all gene-cell combinations on a
# specific chromosome.
#
# Usage:
#   Rscript build_extraction_commands.R <manifest_file> <chromosome>
#
# Output:
#   Shell script text with bgenix commands for all genes on that chromosome
################################################################################

build_extraction_commands <- function(manifest, chromosome) {
  # Filter to this chromosome
  chr_genes <- manifest |>
    dplyr::filter(chromosome == !!chromosome)

  if (nrow(chr_genes) == 0) {
    stop(sprintf("No genes found on chromosome %s", chromosome))
  }

  # Format chromosome for UKBB file naming (1 -> 01, X -> 0X)
  chr_formatted <- if (chromosome == "X") {
    "0X"
  } else if (chromosome == "Y") {
    "0Y"
  } else if (chromosome == "MT") {
    "MT"
  } else {
    sprintf("%02d", as.integer(chromosome))
  }

  # BGEN file name
  bgen_file <- sprintf("ukb22828_c%s_b0_v3.bgen", chr_formatted)

  # Build header
  script <- c(
    "#!/bin/bash",
    "set -e -x -o pipefail",
    "",
    "################################################################################",
    sprintf("# Chromosome %s Genotype Extraction and Formatting", chromosome),
    sprintf("# Total combinations: %d", nrow(chr_genes)),
    "################################################################################",
    "",
    "echo \"================================================================\"",
    sprintf("echo \"Chromosome %s Extraction\"", chromosome),
    "echo \"================================================================\"",
    sprintf("echo \"Total combinations: %d\"", nrow(chr_genes)),
    "echo \"Started: $(date -u +'%%Y-%%m-%%d %%H:%%M:%%S UTC')\"",
    "echo \"\"",
    "",
    "# Create output directories",
    "mkdir -p extractions",
    "mkdir -p formatted",
    "mkdir -p qc",
    ""
  )

  # Add extraction and formatting commands for each gene-cell combination
  script <- c(script,
    "# ============================================",
    "# Extract and format gene windows",
    "# ============================================",
    "",
    "# Create format directories",
    "mkdir -p formatted/prsice2",
    "mkdir -p formatted/ldpred2",
    "mkdir -p formatted/plink",
    "mkdir -p weights",
    ""
  )

  for (i in seq_len(nrow(chr_genes))) {
    gene <- chr_genes$gene[i]
    cell <- chr_genes$cell_type[i]
    combo <- chr_genes$combination[i]
    window_start <- chr_genes$window_start[i]
    window_end <- chr_genes$window_end[i]

    script <- c(script,
      "# ============================================================================",
      sprintf("# %d. %s", i, combo),
      "# ============================================================================",
      sprintf("echo \"Processing %s (%s:%d-%d)...\"",
              combo, chromosome, window_start, window_end),
      "",
      "# Step 1: Extract genotypes with bgenix",
      sprintf("echo \"  [1/6] Extracting genotypes...\""),
      sprintf("bgenix -g %s -incl-range %s:%d-%d > extractions/%s.bgen",
              bgen_file, chromosome, window_start, window_end, combo),
      "",
      "# Validate extraction",
      sprintf("if [ ! -f extractions/%s.bgen ] || [ ! -s extractions/%s.bgen ]; then",
              combo, combo),
      sprintf("  echo \"  ERROR: Extraction failed for %s\"", combo),
      sprintf("  echo \"%s|EXTRACTION_FAILED\" >> qc/failed_combinations.txt", combo),
      "  continue",
      "fi",
      "",
      "# Validate BGEN header",
      sprintf("if ! bgenix -g extractions/%s.bgen -list >/dev/null 2>&1; then", combo),
      sprintf("  echo \"  ERROR: Invalid BGEN header for %s\"", combo),
      sprintf("  echo \"%s|INVALID_BGEN_HEADER\" >> qc/failed_combinations.txt", combo),
      "  continue",
      "fi",
      "",
      sprintf("BGEN_SIZE=$(du -h extractions/%s.bgen | cut -f1)", combo),
      sprintf("echo \"  Extracted: $BGEN_SIZE\""),
      "",
      "# Step 2: Generate .sample file (companion to BGEN)",
      sprintf("echo \"  [2/6] Generating .sample file...\""),
      sprintf("qctool -g extractions/%s.bgen -os extractions/%s.sample 2>/dev/null || {",
              combo, combo),
      sprintf("  echo -e \"ID_1 ID_2 missing\\n0 0 0\" > extractions/%s.sample", combo),
      "  echo \"    Warning: Created minimal sample file\"",
      "}",
      "",
      "# Copy sample file to PRSice2 format directory",
      sprintf("cp extractions/%s.sample formatted/prsice2/%s.sample", combo, combo),
      "",
      "# Step 3: PRSice2 format (copy BGEN + sample file)",
      sprintf("echo \"  [3/6] Preparing PRSice2 format...\""),
      sprintf("cp extractions/%s.bgen formatted/prsice2/%s.bgen", combo, combo),
      "",
      "# Step 4: Convert to PLINK format",
      sprintf("echo \"  [4/6] Converting to PLINK format...\""),
      "plink2 \\",
      sprintf("  --bgen extractions/%s.bgen ref-first \\", combo),
      sprintf("  --sample extractions/%s.sample \\", combo),
      "  --make-bed \\",
      sprintf("  --out formatted/plink/%s \\", combo),
      "  --output-chr chrM \\",
      "  --set-all-var-ids @:#:\\$r:\\$a \\",
      "  --new-id-max-allele-len 1000 \\",
      "  --threads 1 \\",
      "  --memory 4000 \\",
      "  2>&1 | grep -v \"Warning\" || true",
      "",
      "# Validate PLINK conversion",
      sprintf("if [ ! -f formatted/plink/%s.bed ]; then", combo),
      sprintf("  echo \"  ERROR: PLINK conversion failed for %s\"", combo),
      sprintf("  echo \"%s|PLINK_CONVERSION_FAILED\" >> qc/failed_combinations.txt", combo),
      "  continue",
      "fi",
      "",
      "# Step 5: Extract variant information and create LDpred2 format",
      sprintf("echo \"  [5/6] Extracting variant information...\""),
      sprintf("awk '{print $1\":\"$4\":\"$6\":\"$5\"\\t\"$2\"\\t\"$5\"\\t\"$6}' formatted/plink/%s.bim > qc/%s_snp_info.txt",
              combo, combo),
      "",
      sprintf("SNP_COUNT=$(wc -l < qc/%s_snp_info.txt)", combo),
      "echo \"    Extracted $SNP_COUNT SNPs\"",
      "",
      "# SNP count validation",
      "if [ \"$SNP_COUNT\" -lt 10 ]; then",
      "  echo \"    WARNING: Low SNP count ($SNP_COUNT < 10)\"",
      "fi",
      "if [ \"$SNP_COUNT\" -gt 100000 ]; then",
      "  echo \"    WARNING: High SNP count ($SNP_COUNT > 100,000)\"",
      "fi",
      "",
      "# Create LDpred2 variant file",
      sprintf("echo -e \"snp_id\\trsid\\ta1\\ta2\" > formatted/ldpred2/%s_variants.txt", combo),
      sprintf("cat qc/%s_snp_info.txt >> formatted/ldpred2/%s_variants.txt", combo, combo),
      "",
      "# Step 6: Create placeholder weight file",
      sprintf("echo \"  [6/6] Creating placeholder weight file...\""),
      sprintf("echo -e \"snp_id\\trsid\\teffect_allele\\tother_allele\\tbeta\\tse\\tpval\" > weights/%s_weights_template.txt", combo),
      sprintf("echo \"Note: Weight file will be populated with eQTL data in subsequent processing\" >> weights/%s_weights_template.txt", combo),
      "",
      "# Create QC summary",
      sprintf("BED_SIZE=$(du -h formatted/plink/%s.bed | cut -f1)", combo),
      sprintf("cat > qc/%s_qc.txt <<EOFQC", combo),
      "Gene-Cell Combination QC Summary",
      "================================",
      sprintf("Combination: %s", combo),
      sprintf("Gene: %s", gene),
      sprintf("Cell Type: %s", cell),
      sprintf("Chromosome: %s", chromosome),
      sprintf("Window: %s:%d-%d", chromosome, window_start, window_end),
      "",
      "File Sizes:",
      "-----------",
      "BGEN: $BGEN_SIZE",
      "PLINK BED: $BED_SIZE",
      "",
      "SNP Metrics:",
      "------------",
      "Total SNPs: $SNP_COUNT",
      "",
      "Output Files:",
      "-------------",
      sprintf("PRSice2: formatted/prsice2/%s.bgen", combo),
      sprintf("PRSice2: formatted/prsice2/%s.sample", combo),
      sprintf("PLINK: formatted/plink/%s.{bed,bim,fam}", combo),
      sprintf("LDpred2: formatted/ldpred2/%s_variants.txt", combo),
      sprintf("Weights: weights/%s_weights_template.txt", combo),
      "",
      "Status: COMPLETE",
      "EOFQC",
      "",
      sprintf("echo \"  Complete: %s ($SNP_COUNT SNPs)\"", combo),
      ""
    )
  }

  # Add QC summary generation
  script <- c(script,
    "# ============================================",
    "# Generate extraction QC summary",
    "# ============================================",
    "",
    "echo \"Generating QC summary...\"",
    "",
    "# Calculate success/failure counts",
    sprintf("TOTAL_COMBINATIONS=%d", nrow(chr_genes)),
    "SUCCESSFUL_COUNT=$(find extractions -name '*.bgen' -type f ! -empty | wc -l)",
    "FAILED_COUNT=0",
    "if [ -f qc/failed_combinations.txt ]; then",
    "  FAILED_COUNT=$(wc -l < qc/failed_combinations.txt)",
    "fi",
    "",
    "cat > qc/extraction_summary.txt <<EOFQC",
    "================================================================",
    sprintf("Chromosome %s Extraction Summary", chromosome),
    "================================================================",
    "",
    "Extraction Date: $(date -u +'%%Y-%%m-%%d %%H:%%M:%%S UTC')",
    sprintf("Chromosome: %s", chromosome),
    sprintf("BGEN File: %s", bgen_file),
    "",
    "Status Counts:",
    "Total Combinations Processed: $TOTAL_COMBINATIONS",
    "Successful Extractions: $SUCCESSFUL_COUNT",
    "Failed Extractions: $FAILED_COUNT",
    "",
    "Extractions:",
    ""
  )

  # Add file listing
  for (i in seq_len(nrow(chr_genes))) {
    combo <- chr_genes$combination[i]
    script <- c(script,
      sprintf("  %d. %s: $(ls -lh extractions/%s.bgen | awk '{print $5}')",
              i, combo, combo)
    )
  }

  script <- c(script,
    "",
    "Failed Combinations:",
    "if [ -f qc/failed_combinations.txt ]; then",
    "  cat qc/failed_combinations.txt",
    "else",
    "  echo \"None - all extractions succeeded!\"",
    "fi",
    "",
    "================================================================",
    "EOFQC",
    "",
    "echo \"\"",
    "echo \"Extraction complete!\"",
    "echo \"Output directory structure:\"",
    "ls -lh extractions/ | head -20",
    ""
  )

  # Return as single string
  paste(script, collapse = "\n")
}

# Main execution
if (!interactive()) {
  args <- commandArgs(trailingOnly = TRUE)

  if (length(args) != 2) {
    cat("Usage: Rscript build_extraction_commands.R <manifest_file> <chromosome>\n")
    cat("\n")
    cat("Example:\n")
    cat("  Rscript build_extraction_commands.R manifest.csv 19\n")
    quit(status = 1)
  }

  manifest_file <- args[1]
  chromosome <- args[2]

  # Load manifest
  suppressPackageStartupMessages({
    library(dplyr)
    library(readr)
  })

  manifest <- readr::read_csv(manifest_file, show_col_types = FALSE)

  # Generate commands
  script_text <- build_extraction_commands(manifest, chromosome)

  # Output to stdout
  cat(script_text)
}
