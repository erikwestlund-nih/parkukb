#!/bin/bash
# Job 06: Harmonize eQTL Summary Statistics
# Matches eQTL SNPs to UKBB genotypes and harmonizes allele codes

set -e -x -o pipefail

main() {
    echo "================================================================"
    echo "Job 06: eQTL Harmonization"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "Chromosome: $chromosome"
    echo "AF threshold: $af_threshold"
    echo "Palindromic threshold: $palindromic_threshold"
    echo ""

    # Create output directories matching dxapp.json output spec
    mkdir -p /home/dnanexus/out/weight_file
    mkdir -p /home/dnanexus/out/qc_summary

    # Create working directory
    WORKDIR="/home/dnanexus/work"
    mkdir -p "$WORKDIR"
    cd "$WORKDIR"

    # Download inputs
    echo "Downloading input files..."
    dx-download-all-inputs --parallel
    echo ""

    # Find downloaded files
    EQTL_FILE=$(find /home/dnanexus/in/eqtl_file -type f | head -1)
    BIM_FILE=$(find /home/dnanexus/in/bim_file -type f | head -1)
    FREQ_FILE=$(find /home/dnanexus/in/freq_file -type f | head -1)

    if [ -z "$EQTL_FILE" ]; then
        echo "ERROR: eQTL file not found"
        exit 1
    fi

    if [ -z "$BIM_FILE" ]; then
        echo "ERROR: BIM file not found"
        exit 1
    fi

    if [ -z "$FREQ_FILE" ]; then
        echo "ERROR: Frequency file not found"
        exit 1
    fi

    echo "eQTL file: $EQTL_FILE"
    echo "BIM file: $BIM_FILE"
    echo "Frequency file: $FREQ_FILE"
    echo ""

    # Output prefix
    OUTPUT_PREFIX="${gene}_${cell_type}"

    # Install R packages if needed
    echo "Setting up R environment..."
    if ! Rscript -e "library(data.table)" 2>/dev/null; then
        echo "Installing data.table..."
        Rscript -e "install.packages('data.table', repos='https://cloud.r-project.org')"
    fi
    echo ""

    # Create R harmonization script inline to avoid DNAnexus resource path issues
    cat > "$WORKDIR/harmonize_eqtl.R" <<'RSCRIPT'
#!/usr/bin/env Rscript
# Job 06: Harmonize eQTL Summary Statistics
# Fixes v1 allele fabrication bug with proper strand flipping

suppressPackageStartupMessages({
  library(data.table)
})

#' Get complement of DNA base
complement <- function(allele) {
  complement_map <- c("A" = "T", "T" = "A", "C" = "G", "G" = "C")
  complement_map[allele]
}

#' Check if SNP is palindromic (A/T or C/G)
is_palindromic <- function(a1, a2) {
  (a1 == "A" & a2 == "T") | (a1 == "T" & a2 == "A") |
    (a1 == "C" & a2 == "G") | (a1 == "G" & a2 == "C")
}

#' Harmonize alleles between eQTL and UKBB data
harmonize_alleles <- function(eqtl_a1, eqtl_a2, ukbb_alt, ukbb_ref, beta,
                               eqtl_af = NA, ukbb_af = NA, palindromic_threshold = 0.45) {

  # Ensure uppercase
  eqtl_a1 <- toupper(eqtl_a1)
  eqtl_a2 <- toupper(eqtl_a2)
  ukbb_alt <- toupper(ukbb_alt)
  ukbb_ref <- toupper(ukbb_ref)

  # Calculate AF difference if available
  af_diff <- if (!is.na(eqtl_af) && !is.na(ukbb_af)) abs(eqtl_af - ukbb_af) else NA

  # Check for palindromic SNPs
  palindromic <- is_palindromic(eqtl_a1, eqtl_a2)

  # Scenario 1: Direct match (eQTL A1/A2 = UKBB ALT/REF)
  if (eqtl_a1 == ukbb_alt && eqtl_a2 == ukbb_ref) {
    return(list(
      harmonized = TRUE,
      action = "direct",
      new_a1 = eqtl_a1,
      new_a2 = eqtl_a2,
      new_beta = beta,
      af_diff = af_diff
    ))
  }

  # Scenario 2: Allele swap (eQTL A1/A2 = UKBB REF/ALT)
  if (eqtl_a1 == ukbb_ref && eqtl_a2 == ukbb_alt) {
    return(list(
      harmonized = TRUE,
      action = "swap",
      new_a1 = ukbb_alt,  # Use UKBB ALT as A1
      new_a2 = ukbb_ref,  # Use UKBB REF as A2
      new_beta = -beta,   # Negate beta
      af_diff = af_diff
    ))
  }

  # Get complementary alleles
  eqtl_a1_comp <- complement(eqtl_a1)
  eqtl_a2_comp <- complement(eqtl_a2)

  # Scenario 3: Strand flip (complement of eQTL = UKBB)
  if (eqtl_a1_comp == ukbb_alt && eqtl_a2_comp == ukbb_ref) {
    return(list(
      harmonized = TRUE,
      action = "strand_flip",
      new_a1 = ukbb_alt,  # Use UKBB alleles (already on correct strand)
      new_a2 = ukbb_ref,
      new_beta = beta,    # Keep beta (strand flip doesn't change direction)
      af_diff = af_diff
    ))
  }

  # Scenario 4: Strand flip + swap
  if (eqtl_a1_comp == ukbb_ref && eqtl_a2_comp == ukbb_alt) {
    return(list(
      harmonized = TRUE,
      action = "flip_swap",
      new_a1 = ukbb_alt,
      new_a2 = ukbb_ref,
      new_beta = -beta,   # Negate for swap
      af_diff = af_diff
    ))
  }

  # Scenario 5: Palindromic SNP (ambiguous)
  if (palindromic) {
    # Use AF to disambiguate if available
    if (!is.na(eqtl_af) && !is.na(ukbb_af)) {
      # If AF are very different, likely different strands
      if (af_diff > 0.40) {
        # Assume strand flip
        return(list(
          harmonized = TRUE,
          action = "palindromic_flip",
          new_a1 = ukbb_alt,
          new_a2 = ukbb_ref,
          new_beta = beta,
          af_diff = af_diff
        ))
      } else if (eqtl_af >= palindromic_threshold && eqtl_af <= (1 - palindromic_threshold)) {
        # AF around 0.5, ambiguous
        return(list(
          harmonized = FALSE,
          action = "palindromic_ambiguous",
          new_a1 = NA,
          new_a2 = NA,
          new_beta = NA,
          af_diff = af_diff
        ))
      } else {
        # AF clear, assume same orientation
        return(list(
          harmonized = TRUE,
          action = "palindromic_direct",
          new_a1 = ukbb_alt,
          new_a2 = ukbb_ref,
          new_beta = if (eqtl_a1 == ukbb_alt) beta else -beta,
          af_diff = af_diff
        ))
      }
    } else {
      # No AF info, exclude palindromic SNPs to be safe
      return(list(
        harmonized = FALSE,
        action = "palindromic_no_af",
        new_a1 = NA,
        new_a2 = NA,
        new_beta = NA,
        af_diff = NA
      ))
    }
  }

  # No match
  return(list(
    harmonized = FALSE,
    action = "no_match",
    new_a1 = NA,
    new_a2 = NA,
    new_beta = NA,
    af_diff = af_diff
  ))
}

#' Main harmonization function
harmonize_eqtl_main <- function(eqtl_file, bim_file, freq_file, gene, cell_type, chromosome,
                                 af_threshold = 0.20, palindromic_threshold = 0.45,
                                 output_prefix) {

  cat("================================================================\n")
  cat("Job 06: eQTL Harmonization\n")
  cat("================================================================\n\n")
  cat("Gene:", gene, "\n")
  cat("Cell type:", cell_type, "\n")
  cat("Chromosome:", chromosome, "\n")
  cat("AF threshold:", af_threshold, "\n")
  cat("Palindromic threshold:", palindromic_threshold, "\n\n")

  # Load eQTL summary statistics
  cat("Loading eQTL summary statistics...\n")
  eqtl <- fread(eqtl_file, data.table = TRUE)
  cat("  Loaded", nrow(eqtl), "eQTL variants\n")

  # Check required columns
  required_cols <- c("SNP", "CHR", "BP", "A1", "A2", "BETA", "SE", "P")
  missing_cols <- setdiff(required_cols, names(eqtl))
  if (length(missing_cols) > 0) {
    stop("eQTL file missing required columns: ", paste(missing_cols, collapse = ", "))
  }

  # Standardize chromosome format (remove chr prefix)
  eqtl[, CHR := gsub("chr", "", CHR)]

  # Filter to target chromosome
  eqtl <- eqtl[CHR == chromosome]
  cat("  Filtered to chromosome", chromosome, ":", nrow(eqtl), "variants\n\n")

  if (nrow(eqtl) == 0) {
    stop("No eQTL variants found for chromosome ", chromosome)
  }

  # Rename allele columns to avoid clashes after merging
  setnames(eqtl, old = c("CHR", "A1", "A2"),
                 new = c("CHR_eqtl", "EQTL_A1", "EQTL_A2"))

  # Determine coordinate system for matching (prefer hg19 liftover cols if available)
  if (all(c("chr19", "pos19") %in% names(eqtl))) {
    eqtl[, MATCH_CHR := gsub("chr", "", chr19)]
    eqtl[, MATCH_POS := as.integer(pos19)]
    cat("  Using liftover coordinates chr19/pos19\n\n")
  } else if (all(c("chr38", "pos38") %in% names(eqtl))) {
    eqtl[, MATCH_CHR := gsub("chr", "", chr38)]
    eqtl[, MATCH_POS := as.integer(pos38)]
    cat("  Using chr38/pos38 coordinates\n\n")
  } else {
    eqtl[, MATCH_CHR := CHR_eqtl]
    eqtl[, MATCH_POS := as.integer(BP)]
    cat("  Using BP column for coordinates (fallback)\n\n")
  }

  # Load UKBB .bim file
  cat("Loading UKBB genotype variants (.bim file)...\n")
  # PLINK .bim format: CHR, ID, cM, POS, A1, A2
  bim <- fread(
    bim_file,
    col.names = c("CHR_bim", "ID", "cM", "POS", "UKBB_ALT", "UKBB_REF"),
    data.table = TRUE
  )
  bim[, `:=`(
    CHR_bim = gsub("chr", "", CHR_bim),
    UKBB_ALT = toupper(UKBB_ALT),
    UKBB_REF = toupper(UKBB_REF)
  )]
  bim[, CHR := CHR_bim]
  cat("  Loaded", nrow(bim), "UKBB variants\n")

  # Parse position from ID if needed (format: chr:pos:ref:alt)
  if (!"POS" %in% names(bim) || all(is.na(bim$POS))) {
    bim[, POS := as.integer(sub(".*:(\\d+):.*", "\\1", ID))]
  }

  # Standardize chromosome
  bim[, CHR := gsub("chr", "", CHR)]

  # Load UKBB frequency file
  cat("Loading UKBB allele frequencies (.afreq file)...\n")
  # PLINK2 .afreq format: #CHROM, ID, REF, ALT, ALT_FREQS, OBS_CT
  freq <- fread(freq_file, data.table = TRUE)
  cat("  Loaded", nrow(freq), "frequency records\n")

  # Merge frequency data with bim
  # Match by ID (variant identifier)
  bim <- merge(bim, freq[, .(ID, UKBB_AF = ALT_FREQS)], by = "ID", all.x = TRUE)
  cat("  Merged frequencies:", sum(!is.na(bim$UKBB_AF)), "of", nrow(bim), "variants\n\n")

  # Create matching key (chr:pos)
  eqtl[, match_key := paste0(MATCH_CHR, ":", MATCH_POS)]
  bim[, match_key := paste0(CHR, ":", POS)]

  cat("Matching SNPs by position (chr:pos)...\n")

  # Match by position
  matched <- merge(eqtl, bim, by = "match_key", suffixes = c("_eqtl", "_bim"), all.x = FALSE, all.y = FALSE)
  cat("  Matched", nrow(matched), "SNPs by position\n")
  cat("  Match rate:", sprintf("%.1f%%", 100 * nrow(matched) / nrow(eqtl)), "\n\n")

  if (nrow(matched) == 0) {
    stop("No SNPs matched between eQTL and UKBB data")
  }

  # Check for AF in eQTL data (may be named AF, MAF, or EAF)
  eqtl_af_col <- NA_character_
  for (af_name in c("AF", "MAF", "EAF", "FRQ")) {
    if (af_name %in% names(matched)) {
      eqtl_af_col <- af_name
      cat("  Found eQTL AF column:", af_name, "\n")
      break
    }
    candidate <- paste0(af_name, "_eqtl")
    if (candidate %in% names(matched)) {
      eqtl_af_col <- candidate
      cat("  Found eQTL AF column:", af_name, "\n")
      break
    }
  }

  # Harmonize alleles
  cat("Harmonizing alleles...\n")

  harmonization_results <- matched[, {
    # Extract AF values if available
    eqtl_af_val <- if (!is.na(eqtl_af_col)) get(eqtl_af_col) else NA_real_
    ukbb_af_val <- if ("UKBB_AF" %in% names(matched)) UKBB_AF else NA_real_

    result <- harmonize_alleles(
      eqtl_a1 = EQTL_A1,
      eqtl_a2 = EQTL_A2,
      ukbb_alt = UKBB_ALT,
      ukbb_ref = UKBB_REF,
      beta = BETA,
      eqtl_af = eqtl_af_val,
      ukbb_af = ukbb_af_val,
      palindromic_threshold = palindromic_threshold
    )
    list(
      harmonized = as.logical(result$harmonized),
      action = as.character(result$action),
      new_a1 = ifelse(is.null(result$new_a1), NA_character_, as.character(result$new_a1)),
      new_a2 = ifelse(is.null(result$new_a2), NA_character_, as.character(result$new_a2)),
      new_beta = as.numeric(result$new_beta),
      af_diff = as.numeric(result$af_diff)
    )
  }, by = seq_len(nrow(matched))]

  # Add harmonization results to matched data
  matched[, `:=`(
    harmonized = harmonization_results$harmonized,
    action = harmonization_results$action,
    harmonized_a1 = harmonization_results$new_a1,
    harmonized_a2 = harmonization_results$new_a2,
    harmonized_beta = harmonization_results$new_beta,
    af_diff = harmonization_results$af_diff
  )]

  # Summarize harmonization actions
  action_summary <- matched[, .N, by = action]
  cat("\nHarmonization actions:\n")
  for (i in 1:nrow(action_summary)) {
    cat(sprintf("  %s: %d\n", action_summary$action[i], action_summary$N[i]))
  }

  # Filter to successfully harmonized SNPs
  harmonized_data <- matched[harmonized == TRUE]
  cat("\nSuccessfully harmonized:", nrow(harmonized_data), "SNPs\n")

  # Check AF concordance if available
  if ("af_diff" %in% names(harmonized_data) && any(!is.na(harmonized_data$af_diff))) {
    af_issues <- harmonized_data[!is.na(af_diff) & af_diff > af_threshold]
    if (nrow(af_issues) > 0) {
      cat("  WARNING:", nrow(af_issues), "SNPs have AF difference >", af_threshold, "\n")
      # Exclude these SNPs
      harmonized_data <- harmonized_data[is.na(af_diff) | af_diff <= af_threshold]
      cat("  After AF filter:", nrow(harmonized_data), "SNPs retained\n")
    }
  }

  if (nrow(harmonized_data) == 0) {
    stop("No SNPs passed harmonization and QC filters")
  }

  # Generate weight file
  cat("\nGenerating weight file...\n")

  # Create standardized SNP ID (chr:pos format)
  harmonized_data[, SNP_ID := paste0(MATCH_CHR, ":", MATCH_POS)]

  # Create weight file with harmonized alleles
  weight_file <- harmonized_data[, .(
    SNP = SNP_ID,
    CHR = MATCH_CHR,
    POS = MATCH_POS,
    A1 = harmonized_a1,  # Effect allele (harmonized)
    A2 = harmonized_a2,  # Reference allele (harmonized)
    BETA = harmonized_beta,  # Harmonized beta
    SE = SE,
    P = P
  )]

  # Remove any duplicates (shouldn't be any, but check)
  dup_count <- sum(duplicated(weight_file$SNP))
  if (dup_count > 0) {
    cat("  WARNING: Removing", dup_count, "duplicate SNPs\n")
    weight_file <- weight_file[!duplicated(SNP)]
  }

  # Sort by position
  setorder(weight_file, POS)

  # Save weight file
  weight_filename <- paste0(output_prefix, "_weights.txt")
  fwrite(weight_file, weight_filename, sep = "\t", quote = FALSE)
  cat("  Saved:", weight_filename, "\n")
  cat("  Final SNP count:", nrow(weight_file), "\n\n")

  # Generate QC report
  cat("Generating QC report...\n")

  qc_filename <- paste0(output_prefix, "_qc_summary.txt")

  qc_report <- paste0(
    "Gene: ", gene, "\n",
    "Cell_Type: ", cell_type, "\n",
    "Chromosome: ", chromosome, "\n\n",

    "QC Thresholds:\n",
    "  AF difference threshold: ", af_threshold, "\n",
    "  Palindromic SNP threshold: ", palindromic_threshold, "\n\n",

    "SNP Counts:\n",
    "  Total eQTL SNPs: ", nrow(eqtl), "\n",
    "  Matched UKBB SNPs: ", nrow(matched), "\n",
    "  Match rate: ", sprintf("%.1f%%", 100 * nrow(matched) / nrow(eqtl)), "\n",
    "  Successfully harmonized: ", nrow(harmonized_data), "\n",
    "  Final weight file SNPs: ", nrow(weight_file), "\n\n",

    "Harmonization Actions:\n"
  )

  for (i in 1:nrow(action_summary)) {
    qc_report <- paste0(qc_report, sprintf("  %s: %d\n", action_summary$action[i], action_summary$N[i]))
  }

  # Add AF statistics if available
  if ("af_diff" %in% names(matched) && any(!is.na(matched$af_diff))) {
    af_stats <- matched[!is.na(af_diff)]
    qc_report <- paste0(
      qc_report, "\n",
      "Allele Frequency Concordance:\n",
      "  SNPs with AF info: ", nrow(af_stats), "\n",
      "  Mean AF difference: ", sprintf("%.4f", mean(af_stats$af_diff)), "\n",
      "  Max AF difference: ", sprintf("%.4f", max(af_stats$af_diff)), "\n",
      "  SNPs with AF diff > ", af_threshold, ": ", sum(af_stats$af_diff > af_threshold), "\n"
    )
  }

  qc_report <- paste0(
    qc_report, "\n",
    "Processing Timestamp: ", format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ"), "\n",
    "Status: SUCCESS\n"
  )

  writeLines(qc_report, qc_filename)
  cat("  Saved:", qc_filename, "\n\n")

  cat("================================================================\n")
  cat("Harmonization complete!\n")
  cat("================================================================\n\n")
  cat("Gene:", gene, "\n")
  cat("Cell type:", cell_type, "\n")
  cat("eQTL SNPs:", nrow(eqtl), "\n")
  cat("Matched SNPs:", nrow(matched), "\n")
  cat("Harmonized SNPs:", nrow(weight_file), "\n")
  cat("Match rate:", sprintf("%.1f%%", 100 * nrow(matched) / nrow(eqtl)), "\n\n")

  return(list(
    weight_file = weight_filename,
    qc_file = qc_filename,
    n_eqtl = nrow(eqtl),
    n_matched = nrow(matched),
    n_harmonized = nrow(weight_file)
  ))
}

# Parse command line arguments
args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 7) {
  cat("Usage: harmonize_eqtl.R <eqtl_file> <bim_file> <freq_file> <gene> <cell_type> <chromosome> <output_prefix> [af_threshold] [palindromic_threshold]\n")
  quit(status = 1)
}

eqtl_file <- args[1]
bim_file <- args[2]
freq_file <- args[3]
gene <- args[4]
cell_type <- args[5]
chromosome <- args[6]
output_prefix <- args[7]
af_threshold <- if (length(args) >= 8) as.numeric(args[8]) else 0.20
palindromic_threshold <- if (length(args) >= 9) as.numeric(args[9]) else 0.45

# Run harmonization
result <- harmonize_eqtl_main(
  eqtl_file = eqtl_file,
  bim_file = bim_file,
  freq_file = freq_file,
  gene = gene,
  cell_type = cell_type,
  chromosome = chromosome,
  af_threshold = af_threshold,
  palindromic_threshold = palindromic_threshold,
  output_prefix = output_prefix
)

cat("Harmonization complete!\n")
RSCRIPT

    # Run harmonization
    echo "================================================================"
    echo "Running harmonization R script..."
    echo "  eQTL file: $EQTL_FILE"
    echo "  BIM file: $BIM_FILE"
    echo "  Freq file: $FREQ_FILE"
    echo "  Gene: $gene"
    echo "  Cell type: $cell_type"
    echo "  Chromosome: $chromosome"
    echo "  AF threshold: $af_threshold"
    echo "  Palindromic threshold: $palindromic_threshold"
    echo "================================================================"
    echo ""

    set +e
    Rscript "$WORKDIR/harmonize_eqtl.R" \
        "$EQTL_FILE" \
        "$BIM_FILE" \
        "$FREQ_FILE" \
        "$gene" \
        "$cell_type" \
        "$chromosome" \
        "$OUTPUT_PREFIX" \
        "$af_threshold" \
        "$palindromic_threshold" \
        2>&1 | tee harmonization.log

    HARMONIZE_EXIT_CODE=$?
    set -e

    if [ $HARMONIZE_EXIT_CODE -ne 0 ]; then
        echo "ERROR: Harmonization R script failed with exit code $HARMONIZE_EXIT_CODE"
        echo "Log contents:"
        cat harmonization.log
        exit 1
    fi

    echo ""
    echo "Harmonization completed successfully!"
    echo ""

    # Check outputs exist
    WEIGHT_FILE="${OUTPUT_PREFIX}_weights.txt"
    QC_FILE="${OUTPUT_PREFIX}_qc_summary.txt"

    if [ ! -f "$WEIGHT_FILE" ]; then
        echo "ERROR: Weight file not created"
        exit 1
    fi

    if [ ! -f "$QC_FILE" ]; then
        echo "ERROR: QC file not created"
        exit 1
    fi

    # Get output statistics
    SNP_COUNT=$(tail -n +2 "$WEIGHT_FILE" | wc -l)
    WEIGHT_SIZE=$(stat -c%s "$WEIGHT_FILE" 2>/dev/null || stat -f%z "$WEIGHT_FILE" 2>/dev/null)

    echo "Output statistics:"
    echo "  Weight file: $WEIGHT_FILE"
    echo "  SNP count: $SNP_COUNT"
    echo "  File size: $WEIGHT_SIZE bytes"
    echo ""

    # Warnings for unexpected results
    if [ "$SNP_COUNT" -lt 10 ]; then
        echo "WARNING: Very few SNPs in weight file ($SNP_COUNT < 10)"
        echo "WARNING: Very few SNPs in weight file ($SNP_COUNT < 10)" >> "$QC_FILE"
    fi

    # Show QC summary
    echo "QC Summary:"
    cat "$QC_FILE"
    echo ""

    # Move outputs to standard output directories
    mv "$WEIGHT_FILE" /home/dnanexus/out/weight_file/
    mv "$QC_FILE" /home/dnanexus/out/qc_summary/

    # Upload all outputs to DNAnexus
    echo "Uploading outputs to DNAnexus..."
    dx-upload-all-outputs
    echo ""

    echo ""
    echo "================================================================"
    echo "Harmonization complete!"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "SNPs in weight file: $SNP_COUNT"
    echo ""
}

# Invoke main function
main
