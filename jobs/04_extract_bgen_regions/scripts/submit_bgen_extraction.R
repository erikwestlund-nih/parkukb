#!/usr/bin/env Rscript

# Submit BGEN extraction jobs using swiss-army-knife
# Job 04: Extract BGEN Regions
#
# This script reads the gene-cell manifest and submits swiss-army-knife jobs
# to extract genomic regions from UK Biobank BGEN files using bgenix.
#
# Usage:
#   Rscript submit_bgen_extraction.R --chromosome 19 --test
#   Rscript submit_bgen_extraction.R --chromosome all --production

library(optparse)

# Parse arguments
option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = "19",
              help = "Chromosome to process (1-22, X, Y, MT, or 'all') [default: %default]"),
  make_option(c("-m", "--manifest"), type = "character",
              default = "data/final/public/gene_cell_manifest_v1.0.csv",
              help = "Path to gene-cell manifest [default: %default]"),
  make_option(c("-t", "--test"), action = "store_true", default = FALSE,
              help = "Test mode: only extract APOE, AKT2, KEAP1 [default: %default]"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/extracted_genotypes",
              help = "DNAnexus destination path [default: %default]"),
  make_option(c("-i", "--instance-type"), type = "character",
              default = "mem1_ssd2_v2_x8",
              help = "Instance type for swiss-army-knife jobs [default: %default]"),
  make_option(c("--dry-run"), action = "store_true", default = FALSE,
              help = "Print commands without submitting [default: %default]")
)

opt <- parse_args(OptionParser(option_list = option_list))

# Read manifest
message("Reading manifest: ", opt$manifest)
manifest <- read.csv(opt$manifest, stringsAsFactors = FALSE)

# Filter by chromosome
if (opt$chromosome != "all") {
  manifest <- manifest[manifest$chromosome == opt$chromosome, ]
  message("Filtered to chromosome ", opt$chromosome, ": ", nrow(manifest), " combinations")
}

# Test mode: only APOE, AKT2, KEAP1
if (opt$test) {
  test_genes <- c("APOE", "AKT2", "KEAP1")
  manifest <- manifest[manifest$gene %in% test_genes, ]
  message("Test mode: filtered to ", paste(test_genes, collapse = ", "),
          ": ", nrow(manifest), " combinations")
}

if (nrow(manifest) == 0) {
  stop("No combinations to process after filtering")
}

# Submission tracking
submission_log <- data.frame(
  combination = character(),
  chromosome = character(),
  job_id = character(),
  status = character(),
  submitted_at = character(),
  stringsAsFactors = FALSE
)

# Submit jobs
for (i in 1:nrow(manifest)) {
  row <- manifest[i, ]

  chr <- row$chromosome
  gene <- row$gene
  cell <- row$cell_type
  combo <- row$combination
  start <- row$window_start
  end <- row$window_end

  # Zero-pad chromosome for coordinates only (UK Biobank uses zero-padded coords but not filenames)
  chr_padded <- ifelse(chr %in% as.character(1:9), sprintf("%02d", as.integer(chr)), chr)

  # DNAnexus file paths (for -iin download) - use regular chr in filename
  bgen_dx_path <- sprintf("/Bulk/Imputation/UKB imputation from genotype/ukb22828_c%s_b0_v3.bgen", chr)
  sample_dx_path <- sprintf("/Bulk/Imputation/UKB imputation from genotype/ukb22828_c%s_b0_v3.sample", chr)

  # Local filenames after download - use regular chr in filename
  bgen_local <- sprintf("ukb22828_c%s_b0_v3.bgen", chr)
  sample_local <- sprintf("ukb22828_c%s_b0_v3.sample", chr)

  # Output filename
  output_file <- sprintf("%s_%s.bgen", gene, cell)

  # Destination path on platform
  dest_path <- sprintf("%s/chr%s", opt$destination, chr)

  # QC output file (goes in qc/ subdirectory with correct suffix)
  qc_file <- sprintf("qc/%s_%s_extraction_qc.txt", gene, cell)

  # Full platform path for BGEN file (file.path handles slashes correctly)
  bgen_full_path <- file.path(dest_path, output_file)

  # Multi-step command with QC validation
  # Use semicolons to ensure failure branch runs even if extraction fails
  # IMPORTANT: No semicolons after 'then', 'else', 'elif'
  # Use local filenames (downloaded via -iin)
  # Use chr_padded for coordinates (UK Biobank uses zero-padded chromosome names)
  extraction_cmd <- paste(
    "mkdir -p qc;",
    sprintf("qctool -g %s -s %s -incl-range %s:%s-%s -og %s -os %s.sample;", bgen_local, sample_local, chr_padded, start, end, output_file, gsub(".bgen", "", output_file)),
    "STATUS=$?;",
    sprintf("if [ $STATUS -eq 0 ] && [ -f %s ] && [ -s %s ]; then", output_file, output_file),
    sprintf("  FILE_SIZE=$(stat -f%%z %s 2>/dev/null || stat -c%%s %s 2>/dev/null);", output_file, output_file),
    sprintf("  echo \"Gene: %s\" > %s;", gene, qc_file),
    sprintf("  echo \"Cell_Type: %s\" >> %s;", cell, qc_file),
    sprintf("  echo \"Chromosome: %s\" >> %s;", chr, qc_file),
    sprintf("  echo \"Genomic_Window: %s:%s-%s\" >> %s;", chr, start, end, qc_file),
    sprintf("  echo \"BGEN_File: %s\" >> %s;", bgen_full_path, qc_file),
    sprintf("  echo \"File_Size_Bytes: $FILE_SIZE\" >> %s;", qc_file),
    sprintf("  echo \"Extraction_Status: SUCCESS\" >> %s;", qc_file),
    "  if [ $FILE_SIZE -lt 102400 ]; then",
    sprintf("    echo \"WARNING: File size unexpectedly small (<100 KB): $FILE_SIZE bytes\" >> %s;", qc_file),
    sprintf("    echo \"WARNING: Extraction %s produced unexpectedly small file (<100 KB): $FILE_SIZE bytes\";", combo),
    "  elif [ $FILE_SIZE -gt 524288000 ]; then",
    sprintf("    echo \"WARNING: File size very large (>500 MB): $FILE_SIZE bytes\" >> %s;", qc_file),
    sprintf("    echo \"WARNING: Extraction %s produced very large file (>500 MB): $FILE_SIZE bytes\";", combo),
    "  fi;",
    sprintf("  echo \"Timestamp: $(date -u +%%Y-%%m-%%dT%%H:%%M:%%SZ)\" >> %s;", qc_file),
    sprintf("  ls -lh %s;", output_file),
    sprintf("  echo \"Extraction complete for %s - File size: $FILE_SIZE bytes\";", combo),
    "else",
    sprintf("  echo \"Gene: %s\" > %s;", gene, qc_file),
    sprintf("  echo \"Cell_Type: %s\" >> %s;", cell, qc_file),
    sprintf("  echo \"Chromosome: %s\" >> %s;", chr, qc_file),
    sprintf("  echo \"Genomic_Window: %s:%s-%s\" >> %s;", chr, start, end, qc_file),
    sprintf("  echo \"BGEN_File: %s\" >> %s;", bgen_full_path, qc_file),
    sprintf("  echo \"Extraction_Status: FAILED\" >> %s;", qc_file),
    sprintf("  echo \"Error: Extraction returned status $STATUS or file is empty\" >> %s;", qc_file),
    sprintf("  echo \"Timestamp: $(date -u +%%Y-%%m-%%dT%%H:%%M:%%SZ)\" >> %s;", qc_file),
    sprintf("  echo \"FAILED: Extraction for %s\";", combo),
    "  exit 1;",
    "fi",
    sep = " "
  )

  # dx run command with -iin to download BGEN and sample files
  # Add trailing slash for --destination
  dx_cmd <- sprintf(
    "dx run swiss-army-knife -iin='%s' -iin='%s' -icmd='%s' --destination='%s/' --instance-type=%s --name='extract_%s' --brief --yes",
    bgen_dx_path, sample_dx_path, extraction_cmd, dest_path, opt$`instance-type`, combo
  )

  # Execute or print
  if (isTRUE(opt$`dry-run`)) {
    message("[DRY RUN] ", combo)
    message("  Command: ", dx_cmd)
  } else {
    message(sprintf("[%d/%d] Submitting %s", i, nrow(manifest), combo))

    # Submit job
    job_id <- tryCatch({
      system(dx_cmd, intern = TRUE)
    }, error = function(e) {
      warning("Failed to submit ", combo, ": ", e$message)
      return(NA)
    })

    # Log submission
    submission_log <- rbind(submission_log, data.frame(
      combination = combo,
      chromosome = chr,
      job_id = ifelse(is.na(job_id), "FAILED", job_id),
      status = ifelse(is.na(job_id), "failed", "submitted"),
      submitted_at = Sys.time(),
      stringsAsFactors = FALSE
    ))

    # Brief delay to avoid overwhelming API
    Sys.sleep(0.5)
  }
}

# Save submission log
if (!isTRUE(opt$`dry-run`) && nrow(submission_log) > 0) {
  timestamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
  log_file <- sprintf("bgen_extraction_submission_%s_chr%s.csv", timestamp, opt$chromosome)
  write.csv(submission_log, log_file, row.names = FALSE)
  message("\nSubmission log saved: ", log_file)
  message("Total submitted: ", sum(submission_log$status == "submitted"), "/", nrow(submission_log))

  if (any(submission_log$status == "failed")) {
    message("WARNING: ", sum(submission_log$status == "failed"), " jobs failed to submit")
  }
}

message("\nDone!")
