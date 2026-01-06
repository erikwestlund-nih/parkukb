#!/usr/bin/env Rscript

# Submit chromosome-level BGEN extraction in chunked batches.
# Each swiss-army-knife job processes a subset of gene-cell combinations
# (default chunk size: 32) to balance throughput and command size limits.

library(optparse)

option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = "19",
              help = "Chromosome to process (1-22, X, Y, MT, or 'all') [default: %default]"),
  make_option(c("-m", "--manifest"), type = "character",
              default = "data/final/public/gene_cell_manifest_v1.0.csv",
              help = "Path to gene-cell manifest [default: %default]"),
  make_option(c("-t", "--test"), action = "store_true", default = FALSE,
              help = "Test mode: restrict to first three genes per chromosome"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/extracted_genotypes",
              help = "DNAnexus destination base path [default: %default]"),
  make_option(c("-i", "--instance-type"), type = "character",
              default = "mem1_ssd2_v2_x8",
              help = "Instance type for swiss-army-knife jobs [default: %default]"),
  make_option(c("-j", "--parallel-jobs"), type = "integer", default = 8,
              help = "Parallel extractions per batch job [default: %default]"),
  make_option(c("--chunk-size"), type = "integer", default = 32,
              help = "Gene/cell combinations per batch job [default: %default]"),
  make_option(c("--dry-run"), action = "store_true", default = FALSE,
              help = "Print commands without submitting")
)

opt <- parse_args(OptionParser(option_list = option_list))

# Read manifest
message("Reading manifest: ", opt$manifest)
manifest <- read.csv(opt$manifest, stringsAsFactors = FALSE)

# Determine chromosomes to process
if (opt$chromosome == "all") {
  chromosomes <- sort(unique(manifest$chromosome))
} else {
  chromosomes <- opt$chromosome
}

chunk_size <- max(1, opt$`chunk-size`)
parallel_jobs <- max(1, opt$`parallel-jobs`)

message("Processing ", length(chromosomes), " chromosome(s): ", paste(chromosomes, collapse = ", "))
message("Chunk size: ", chunk_size, " combos | Parallel jobs inside batch: ", parallel_jobs)

# Submission log
submission_log <- data.frame(
  chromosome = character(),
  chunk_index = integer(),
  chunk_size = integer(),
  job_id = character(),
  status = character(),
  submitted_at = character(),
  stringsAsFactors = FALSE
)

# Helper to build extraction command for a set of manifest rows
build_commands <- function(chunk_manifest, chr, chr_padded, dest_path) {
  individual_commands <- character()
  total <- nrow(chunk_manifest)

  for (idx in seq_len(total)) {
    row <- chunk_manifest[idx, ]

    gene <- row$gene
    cell <- row$cell_type
    combo <- row$combination
    start <- row$window_start
    end <- row$window_end

    output_file <- sprintf("%s_%s.bgen", gene, cell)
    qc_file <- sprintf("qc/%s_%s_extraction_qc.txt", gene, cell)
    bgen_full_path <- file.path(dest_path, output_file)

    cmd <- sprintf(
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
      idx, total, combo,
      sprintf("ukb22828_c%s_b0_v3.bgen", chr), sprintf("ukb22828_c%s_b0_v3.sample", chr),
      chr_padded, start, end, output_file, gsub(".bgen$", "", output_file),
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

    individual_commands <- c(individual_commands, cmd)
  }

  individual_commands
}

for (chr in chromosomes) {
  chr_manifest <- manifest[manifest$chromosome == chr, , drop = FALSE]

  if (nrow(chr_manifest) == 0) {
    message("Skipping chromosome ", chr, ": no combinations in manifest")
    next
  }

  if (opt$test) {
    unique_genes <- unique(chr_manifest$gene)
    keep_genes <- unique_genes[seq_len(min(3, length(unique_genes)))]
    chr_manifest <- chr_manifest[chr_manifest$gene %in% keep_genes, , drop = FALSE]
    message("Test mode: limiting chr", chr, " to ", length(keep_genes), " gene(s)")
  }

  total_combos <- nrow(chr_manifest)
  n_chunks <- ceiling(total_combos / chunk_size)
  message("\n========== Chromosome ", chr, ": ", total_combos, " combos → ", n_chunks, " batch job(s) ==========\n")

  chr_padded <- ifelse(chr %in% as.character(1:9), sprintf("%02d", as.integer(chr)), chr)
  bgen_dx_path <- sprintf("/Bulk/Imputation/UKB imputation from genotype/ukb22828_c%s_b0_v3.bgen", chr)
  sample_dx_path <- sprintf("/Bulk/Imputation/UKB imputation from genotype/ukb22828_c%s_b0_v3.sample", chr)
  dest_path <- sprintf("%s/chr%s", opt$destination, chr)

  for (chunk_idx in seq_len(n_chunks)) {
    chunk_start <- (chunk_idx - 1) * chunk_size + 1
    chunk_end <- min(chunk_idx * chunk_size, total_combos)
    chunk_manifest <- chr_manifest[chunk_start:chunk_end, , drop = FALSE]

    message(sprintf("Submitting chunk %d/%d for chr%s (%d combos)", chunk_idx, n_chunks, chr, nrow(chunk_manifest)))

    commands <- c("mkdir -p qc")
    individual_commands <- build_commands(chunk_manifest, chr, chr_padded, dest_path)

    if (parallel_jobs > 1) {
      n_commands <- length(individual_commands)
      batches <- ceiling(n_commands / parallel_jobs)
      for (batch_idx in seq_len(batches)) {
        start_idx <- (batch_idx - 1) * parallel_jobs + 1
        end_idx <- min(batch_idx * parallel_jobs, n_commands)
        batch_cmds <- individual_commands[start_idx:end_idx]
        commands <- c(commands, paste(paste0(batch_cmds, " &"), collapse = " "), "wait")
      }
    } else {
      commands <- c(commands, individual_commands)
    }

    commands <- c(commands, sprintf("echo \"Chunk %d complete (%d combos)\"", chunk_idx, nrow(chunk_manifest)))
    full_cmd <- paste(commands, collapse = "; ")

    job_name <- sprintf("extract_chr%s_chunk%02d", chr, chunk_idx)
    dx_cmd <- sprintf(
      "dx run swiss-army-knife -iin='%s' -iin='%s' -icmd='%s' --destination='%s/' --instance-type=%s --priority high --name='%s' --brief --yes",
      bgen_dx_path, sample_dx_path, full_cmd, dest_path, opt$`instance-type`, job_name
    )

    if (isTRUE(opt$`dry-run`)) {
      message("[DRY RUN] ", job_name)
      message("  Combos: ", nrow(chunk_manifest))
      message("  First 400 chars of command: ", substr(full_cmd, 1, 400), "…")
      next
    }

    job_id <- tryCatch({
      system(dx_cmd, intern = TRUE)
    }, error = function(e) {
      warning("Failed to submit ", job_name, ": ", e$message)
      NA
    })

    submission_log <- rbind(submission_log, data.frame(
      chromosome = chr,
      chunk_index = chunk_idx,
      chunk_size = nrow(chunk_manifest),
      job_id = ifelse(is.na(job_id), "FAILED", job_id),
      status = ifelse(is.na(job_id), "failed", "submitted"),
      submitted_at = as.character(Sys.time()),
      stringsAsFactors = FALSE
    ))

    if (!is.na(job_id)) {
      message("  Job ID: ", job_id)
    }

    Sys.sleep(1)
  }
}

if (!isTRUE(opt$`dry-run`) && nrow(submission_log) > 0) {
  log_file <- sprintf("scripts/logs/chromosome_chunk_submission_%s.csv",
                      format(Sys.time(), "%Y%m%d_%H%M%S"))
  dir.create(dirname(log_file), recursive = TRUE, showWarnings = FALSE)
  write.csv(submission_log, log_file, row.names = FALSE)

  message("\n===== Submission Summary =====")
  message("Chromosomes submitted: ", length(unique(submission_log$chromosome)))
  message("Total jobs: ", nrow(submission_log))
  message("Submission log: ", log_file)
  message("Monitor: dx find jobs --name 'extract_*' --state running --brief")
}
