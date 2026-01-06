#!/usr/bin/env Rscript
# Submit Job 05: Format Genotypes for PRS
# Converts BGEN files from Job 04 to PLINK format

library(optparse)

# Command line options
option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = NULL,
              help = "Chromosome to process (1-22, X, Y, or 'all')", metavar = "CHR"),
  make_option(c("-m", "--manifest"), type = "character",
              default = "data/final/public/gene_cell_manifest_v1.0.csv",
              help = "Gene-cell manifest file [default: %default]", metavar = "FILE"),
  make_option(c("-s", "--source"), type = "character",
              default = "/outputs/extracted_genotypes",
              help = "Source directory with BGEN files from Job 04 [default: %default]", metavar = "PATH"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/formatted_genotypes",
              help = "Destination directory for PLINK files [default: %default]", metavar = "PATH"),
  make_option(c("-i", "--instance-type"), type = "character",
              default = "mem1_ssd1_v2_x4",
              help = "DNAnexus instance type [default: %default]", metavar = "TYPE"),
  make_option(c("--maf"), type = "double", default = 0.01,
              help = "MAF threshold [default: %default]", metavar = "FLOAT"),
  make_option(c("--hwe"), type = "double", default = 1e-6,
              help = "HWE p-value threshold [default: %default]", metavar = "FLOAT"),
  make_option(c("--geno"), type = "double", default = 0.05,
              help = "Missingness threshold [default: %default]", metavar = "FLOAT"),
  make_option(c("-t", "--test"), action = "store_true", default = FALSE,
              help = "Test mode (chr19 genes only: APOE, AKT2, KEAP1)")
)

opt_parser <- OptionParser(option_list = option_list)
opt <- parse_args(opt_parser)

# Validate inputs
if (is.null(opt$chromosome)) {
  stop("Error: --chromosome is required (1-22, X, Y, or 'all')")
}

if (!file.exists(opt$manifest)) {
  stop(sprintf("Error: Manifest file not found: %s", opt$manifest))
}

cat("================================================================\n")
cat("Job 05: Submit Format Genotypes for PRS\n")
cat("================================================================\n\n")

# Read manifest
manifest <- read.csv(opt$manifest, stringsAsFactors = FALSE)
cat(sprintf("Loaded manifest: %d combinations\n", nrow(manifest)))

# Filter by chromosome
if (opt$chromosome != "all") {
  manifest <- manifest[manifest$chromosome == opt$chromosome, ]
  cat(sprintf("Filtered to chromosome %s: %d combinations\n", opt$chromosome, nrow(manifest)))
}

# Filter for test mode
if (opt$test) {
  test_genes <- c("APOE", "AKT2", "KEAP1")
  manifest <- manifest[manifest$gene %in% test_genes, ]
  cat(sprintf("Test mode: filtered to %s\n", paste(test_genes, collapse = ", ")))
  cat(sprintf("Test combinations: %d\n", nrow(manifest)))
}

if (nrow(manifest) == 0) {
  stop("Error: No combinations to process after filtering")
}

cat("\n")

# Check dx CLI
if (system("dx --version", ignore.stdout = TRUE, ignore.stderr = TRUE) != 0) {
  stop("Error: dx CLI not found. Is dx-toolkit installed?")
}

# Prepare submission tracking
timestamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
chr_label <- if (opt$chromosome == "all") "all" else paste0("chr", opt$chromosome)
if (opt$test) chr_label <- paste0(chr_label, "_test")
log_file <- sprintf("formatting_submission_%s_%s.csv", timestamp, chr_label)

submissions <- data.frame(
  gene = character(),
  cell_type = character(),
  chromosome = character(),
  job_id = character(),
  status = character(),
  timestamp = character(),
  stringsAsFactors = FALSE
)

cat("================================================================\n")
cat("Submitting formatting jobs\n")
cat("================================================================\n\n")

cat(sprintf("Total combinations: %d\n", nrow(manifest)))
cat(sprintf("Source: %s\n", opt$source))
cat(sprintf("Destination: %s\n", opt$destination))
cat(sprintf("Instance type: %s\n", opt$`instance-type`))
cat(sprintf("QC thresholds: MAF=%g, HWE=%g, geno=%g\n", opt$maf, opt$hwe, opt$geno))
cat("\n")

# Submit jobs
for (i in 1:nrow(manifest)) {
  gene <- manifest$gene[i]
  cell <- manifest$cell_type[i]
  chr <- manifest$chromosome[i]
  combo <- sprintf("%s_%s", gene, cell)

  cat(sprintf("[%d/%d] %s (chr%s)... ", i, nrow(manifest), combo, chr))

  # Construct paths
  bgen_path <- sprintf("%s/chr%s/%s_%s.bgen", opt$source, chr, gene, cell)

  # Find file ID (handle duplicates by choosing most recent)
  find_cmd <- sprintf("dx find data --name '%s_%s.bgen' --path '%s/chr%s/' --brief --json", gene, cell, opt$source, chr)
  find_result <- system(find_cmd, intern = TRUE)

  if (length(find_result) == 0) {
    cat(sprintf("X file not found\n"))
    submissions <- rbind(submissions, data.frame(
      gene = gene, cell_type = cell, chromosome = chr,
      job_id = NA, status = "file_not_found",
      timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
      stringsAsFactors = FALSE
    ))
    next
  }

  # Parse JSON to get file IDs and created dates
  file_info <- jsonlite::fromJSON(find_result)

  # If multiple files, pick most recent and warn
  bgen_file <- file_info$id[1]
  if (length(file_info$id) > 1) {
    cat(sprintf("! %d duplicates, using most recent ", length(file_info$id)))
  }

  # Destination: flat structure per chromosome
  dest_path <- sprintf("%s/chr%s", opt$destination, chr)

  # Build dx run command
  # Include chromosome in job name for easier monitoring and filtering
  job_name <- sprintf("format_%s_chr%s", combo, chr)
  dx_cmd <- sprintf(
    "dx run /jobs/parkukb_v2_format_genotypes -ibgen_file='%s' -igene='%s' -icell_type='%s' -ichromosome='%s' -imaf_threshold=%g -ihwe_threshold=%g -igeno_threshold=%g --destination='%s/' --instance-type=%s --name='%s' --brief --yes",
    bgen_file, gene, cell, chr, opt$maf, opt$hwe, opt$geno, dest_path, opt$`instance-type`, job_name
  )

  # Submit job
  result <- tryCatch({
    job_id <- system(dx_cmd, intern = TRUE)
    if (length(job_id) > 0 && grepl("^job-", job_id[1])) {
      job_id <- trimws(job_id[1])
      cat(sprintf("✓ %s\n", job_id))
      list(status = "submitted", job_id = job_id)
    } else {
      cat("✗ failed (unexpected output)\n")
      list(status = "failed", job_id = NA)
    }
  }, error = function(e) {
    cat(sprintf("✗ failed (%s)\n", e$message))
    list(status = "failed", job_id = NA)
  })

  # Record submission
  submissions <- rbind(submissions, data.frame(
    gene = gene,
    cell_type = cell,
    chromosome = chr,
    job_id = result$job_id,
    status = result$status,
    timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    stringsAsFactors = FALSE
  ))
}

cat("\n")
cat("================================================================\n")
cat("Submission Summary\n")
cat("================================================================\n\n")

# Summary stats
total <- nrow(submissions)
submitted <- sum(submissions$status == "submitted")
failed <- sum(submissions$status == "failed")

cat(sprintf("Total combinations: %d\n", total))
cat(sprintf("Successfully submitted: %d (%.1f%%)\n", submitted, 100 * submitted / total))
cat(sprintf("Failed: %d (%.1f%%)\n", failed, 100 * failed / total))
cat("\n")

# Write submission log
write.csv(submissions, log_file, row.names = FALSE, quote = TRUE)
cat(sprintf("Submission log saved: %s\n", log_file))
cat("\n")

if (submitted > 0) {
  cat("Monitor jobs with:\n")
  cat(sprintf("  dx find jobs --name 'format_*' --created-after=-1h\n\n"))

  cat("Check specific job:\n")
  cat(sprintf("  dx describe %s\n\n", submissions$job_id[1]))

  cat("After completion, check outputs:\n")
  cat(sprintf("  dx ls %s/chr%s/\n\n", opt$destination, manifest$chromosome[1]))
}

if (failed > 0) {
  cat("WARNING: Some submissions failed. Check the log file for details.\n")
  cat(sprintf("Failed combinations:\n"))
  failed_combos <- submissions[submissions$status == "failed", ]
  for (i in 1:nrow(failed_combos)) {
    cat(sprintf("  - %s_%s (chr%s)\n",
                failed_combos$gene[i],
                failed_combos$cell_type[i],
                failed_combos$chromosome[i]))
  }
}

cat("\n")
cat("Done!\n")
