#!/usr/bin/env Rscript

# Submit Chromosome-Batched BGEN Extraction
# Job 04: Extract BGEN Regions (Efficient Batching)
#
# This script submits ONE job per chromosome that downloads the BGEN file once
# and extracts all gene-cell combinations for that chromosome.
#
# Efficiency gains:
# - Chr7 with 50 combinations: 50 downloads → 1 download (50x faster)
# - Reduces job count from ~935 to 22
# - Lower API overhead
# - Parallel extraction: Use -j 4 to run 4 extractions concurrently
#
# Usage:
#   Rscript submit_chromosome_batch.R --chromosome 19 --test
#   Rscript submit_chromosome_batch.R --chromosome all
#   Rscript submit_chromosome_batch.R -c 7 -j 4  # 4 parallel extractions
#   Rscript submit_chromosome_batch.R -c all -i mem1_ssd2_v2_x16 -j 8  # 8 parallel on x16 instance

library(optparse)

# Parse arguments
option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = "19",
              help = "Chromosome to process (1-22, X, Y, MT, or 'all') [default: %default]"),
  make_option(c("-m", "--manifest"), type = "character",
              default = "data/final/public/gene_cell_manifest_v1.0.csv",
              help = "Path to gene-cell manifest [default: %default]"),
  make_option(c("-t", "--test"), action = "store_true", default = FALSE,
              help = "Test mode: only extract first 3 genes [default: %default]"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/extracted_genotypes",
              help = "DNAnexus destination path [default: %default]"),
  make_option(c("-i", "--instance-type"), type = "character",
              default = "mem1_ssd2_v2_x8",
              help = "Instance type for batch extraction [default: %default]"),
  make_option(c("-j", "--parallel-jobs"), type = "integer", default = 4,
              help = "Number of parallel extraction jobs (1 = sequential, 4 = 4 parallel) [default: %default]"),
  make_option(c("--dry-run"), action = "store_true", default = FALSE,
              help = "Print commands without submitting [default: %default]")
)

opt <- parse_args(OptionParser(option_list = option_list))

# Read manifest
message("Reading manifest: ", opt$manifest)
manifest <- read.csv(opt$manifest, stringsAsFactors = FALSE)

# Get chromosomes to process
if (opt$chromosome == "all") {
  chromosomes <- unique(manifest$chromosome)
  chromosomes <- chromosomes[order(as.integer(gsub("[^0-9]", "99", chromosomes)))]
} else {
  chromosomes <- opt$chromosome
}

message("Processing ", length(chromosomes), " chromosome(s): ", paste(chromosomes, collapse = ", "))

# Submission tracking
submission_log <- data.frame(
  chromosome = character(),
  n_combinations = integer(),
  job_id = character(),
  status = character(),
  submitted_at = character(),
  stringsAsFactors = FALSE
)

# Process each chromosome
for (chr in chromosomes) {

  # Filter manifest to this chromosome
  chr_manifest <- manifest[manifest$chromosome == chr, ]

  if (nrow(chr_manifest) == 0) {
    message("Skipping chromosome ", chr, ": no combinations in manifest")
    next
  }

  # Test mode: limit to 3 genes
  if (opt$test) {
    test_genes <- unique(chr_manifest$gene)[1:min(3, length(unique(chr_manifest$gene)))]
    chr_manifest <- chr_manifest[chr_manifest$gene %in% test_genes, ]
    message("Test mode: limited to ", length(test_genes), " genes for chr", chr)
  }

  message("\n========================================")
  message("Chromosome ", chr, ": ", nrow(chr_manifest), " combinations")
  message("========================================\n")

  # Zero-pad chromosome for coordinates
  chr_padded <- ifelse(chr %in% as.character(1:9), sprintf("%02d", as.integer(chr)), chr)

  # DNAnexus file paths
  bgen_dx_path <- sprintf("/Bulk/Imputation/UKB imputation from genotype/ukb22828_c%s_b0_v3.bgen", chr)
  sample_dx_path <- sprintf("/Bulk/Imputation/UKB imputation from genotype/ukb22828_c%s_b0_v3.sample", chr)

  # Local filenames after download
  bgen_local <- sprintf("ukb22828_c%s_b0_v3.bgen", chr)
  sample_local <- sprintf("ukb22828_c%s_b0_v3.sample", chr)

  # Destination path
  dest_path <- sprintf("%s/chr%s", opt$destination, chr)

  # Build compound extraction command
  # 1. Create qc directory
  # 2. For each gene-cell combination, run qctool extraction with QC
  # Supports both sequential and parallel execution

  extraction_commands <- c("mkdir -p qc")

  # Determine execution mode
  parallel_jobs <- opt$`parallel-jobs`
  use_parallel <- parallel_jobs > 1

  if (use_parallel) {
    message("Using parallel extraction mode: ", parallel_jobs, " concurrent jobs")
  } else {
    message("Using sequential extraction mode")
  }

  # Build individual extraction commands
  individual_commands <- character()

  for (i in 1:nrow(chr_manifest)) {
    row <- chr_manifest[i, ]

    gene <- row$gene
    cell <- row$cell_type
    combo <- row$combination
    start <- row$window_start
    end <- row$window_end

    output_file <- sprintf("%s_%s.bgen", gene, cell)
    qc_file <- sprintf("qc/%s_%s_extraction_qc.txt", gene, cell)
    bgen_full_path <- file.path(dest_path, output_file)

    # Single extraction with inline QC - wrapped in function for parallel execution
    extraction_cmd <- sprintf(
      paste(
        "{ echo \"[%d/%d] Extracting %s...\";",
        "qctool -g %s -s %s -incl-range %s:%s-%s -og %s -os %s.sample 2>&1 | tail -5;",
        "STATUS=$?;",
        "if [ $STATUS -eq 0 ] && [ -f %s ] && [ -s %s ]; then",
        "  FILE_SIZE=$(stat -f%%z %s 2>/dev/null || stat -c%%s %s 2>/dev/null);",
        "  echo \"Gene: %s\" > %s;",
        "  echo \"Cell_Type: %s\" >> %s;",
        "  echo \"Chromosome: %s\" >> %s;",
        "  echo \"Genomic_Window: %s:%s-%s\" >> %s;",
        "  echo \"BGEN_File: %s\" >> %s;",
        "  echo \"File_Size_Bytes: $FILE_SIZE\" >> %s;",
        "  echo \"Extraction_Status: SUCCESS\" >> %s;",
        "  if [ $FILE_SIZE -lt 102400 ]; then",
        "    echo \"WARNING: File size unexpectedly small (<100 KB): $FILE_SIZE bytes\" >> %s;",
        "  elif [ $FILE_SIZE -gt 524288000 ]; then",
        "    echo \"WARNING: File size very large (>500 MB): $FILE_SIZE bytes\" >> %s;",
        "  fi;",
        "  echo \"Timestamp: $(date -u +%%Y-%%m-%%dT%%H:%%M:%%SZ)\" >> %s;",
        "  echo \"  SUCCESS: %s - $FILE_SIZE bytes\";",
        "else",
        "  echo \"Gene: %s\" > %s;",
        "  echo \"Cell_Type: %s\" >> %s;",
        "  echo \"Chromosome: %s\" >> %s;",
        "  echo \"Genomic_Window: %s:%s-%s\" >> %s;",
        "  echo \"BGEN_File: %s\" >> %s;",
        "  echo \"Extraction_Status: FAILED\" >> %s;",
        "  echo \"Error: Extraction returned status $STATUS or file is empty\" >> %s;",
        "  echo \"Timestamp: $(date -u +%%Y-%%m-%%dT%%H:%%M:%%SZ)\" >> %s;",
        "  echo \"  FAILED: %s\";",
        "fi; }",
        sep = " "
      ),
      i, nrow(chr_manifest), combo,
      bgen_local, sample_local, chr_padded, start, end, output_file, gsub(".bgen", "", output_file),
      output_file, output_file,
      output_file, output_file,
      gene, qc_file,
      cell, qc_file,
      chr, qc_file,
      chr, start, end, qc_file,
      bgen_full_path, qc_file,
      qc_file,
      qc_file,
      qc_file,
      qc_file,
      qc_file,
      combo,
      gene, qc_file,
      cell, qc_file,
      chr, qc_file,
      chr, start, end, qc_file,
      bgen_full_path, qc_file,
      qc_file,
      qc_file,
      qc_file,
      combo
    )

    individual_commands <- c(individual_commands, extraction_cmd)
  }

  # Assemble commands based on execution mode
  if (use_parallel) {
    # Parallel mode: batch commands and run with & and wait
    # Note: Can't use semicolon with &, must join with newline or space
    n_commands <- length(individual_commands)
    n_batches <- ceiling(n_commands / parallel_jobs)

    for (batch_idx in 1:n_batches) {
      start_idx <- (batch_idx - 1) * parallel_jobs + 1
      end_idx <- min(batch_idx * parallel_jobs, n_commands)
      batch_commands <- individual_commands[start_idx:end_idx]

      # Create a single compound command for this batch
      # Background jobs need to be joined with newlines, not semicolons
      batch_cmd <- paste(paste0(batch_commands, " &"), collapse = " ")
      batch_cmd <- paste0(batch_cmd, " wait")

      extraction_commands <- c(extraction_commands, batch_cmd)
    }
  } else {
    # Sequential mode: just append commands
    extraction_commands <- c(extraction_commands, individual_commands)
  }

  # Add final summary
  extraction_commands <- c(
    extraction_commands,
    sprintf("echo \"\"; echo \"Chromosome %s extraction complete: %d combinations processed\"", chr, nrow(chr_manifest))
  )

  # Join all commands with semicolons
  full_cmd <- paste(extraction_commands, collapse = "; ")

  # Build dx run command with priority flag to prevent spot instance interruption
  job_name <- sprintf("extract_chr%s_batch", chr)
  dx_cmd <- sprintf(
    "dx run swiss-army-knife -iin='%s' -iin='%s' -icmd='%s' --destination='%s/' --instance-type=%s --priority high --name='%s' --brief --yes",
    bgen_dx_path, sample_dx_path, full_cmd, dest_path, opt$`instance-type`, job_name
  )

  # Execute or print
  if (isTRUE(opt$`dry-run`)) {
    message("[DRY RUN] Chromosome ", chr)
    message("  Combinations: ", nrow(chr_manifest))
    message("  Job name: ", job_name)
    message("  First 500 chars of command: ", substr(full_cmd, 1, 500), "...")
  } else {
    message("Submitting chromosome ", chr, " batch (", nrow(chr_manifest), " combinations)...")

    # Submit job
    job_id <- tryCatch({
      system(dx_cmd, intern = TRUE)
    }, error = function(e) {
      warning("Failed to submit chr", chr, ": ", e$message)
      return(NA)
    })

    # Log submission
    submission_log <- rbind(submission_log, data.frame(
      chromosome = chr,
      n_combinations = nrow(chr_manifest),
      job_id = ifelse(is.na(job_id), "FAILED", job_id),
      status = ifelse(is.na(job_id), "failed", "submitted"),
      submitted_at = as.character(Sys.time()),
      stringsAsFactors = FALSE
    ))

    if (!is.na(job_id)) {
      message("  Job ID: ", job_id)
    }

    # Brief delay between chromosomes
    Sys.sleep(1)
  }
}

# Save submission log
if (!isTRUE(opt$`dry-run`) && nrow(submission_log) > 0) {
  log_file <- sprintf("scripts/logs/chromosome_batch_submission_%s.csv",
                     format(Sys.time(), "%Y%m%d_%H%M%S"))

  dir.create(dirname(log_file), recursive = TRUE, showWarnings = FALSE)
  write.csv(submission_log, log_file, row.names = FALSE)

  message("\n========================================")
  message("Submission Complete")
  message("========================================\n")
  message("Chromosomes submitted: ", nrow(submission_log))
  message("Total combinations: ", sum(submission_log$n_combinations))
  message("Submission log: ", log_file)
  message("\nMonitor jobs: dx find jobs --state running")
}
