#!/usr/bin/env Rscript
# Submit Job 06: Harmonize eQTL Summary Statistics
# Matches eQTL SNPs to UKBB genotypes and generates weight files

library(optparse)

# Command line options
option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = NULL,
              help = "Chromosome to process (1-22, X, Y, or 'all')", metavar = "CHR"),
  make_option(c("-m", "--manifest"), type = "character",
              default = "data/final/public/gene_cell_manifest_v1.0.csv",
              help = "Gene-cell manifest file [default: %default]", metavar = "FILE"),
  make_option(c("-g", "--genotypes"), type = "character",
              default = "/outputs/formatted_genotypes",
              help = "Job 05 genotypes directory [default: %default]", metavar = "PATH"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/harmonized_weights",
              help = "Destination directory for weight files [default: %default]", metavar = "PATH"),
  make_option(c("-i", "--instance-type"), type = "character",
              default = "mem1_ssd1_v2_x2",
              help = "DNAnexus instance type [default: %default]", metavar = "TYPE"),
  make_option(c("--af-threshold"), type = "double", default = 0.20,
              help = "AF difference threshold [default: %default]", metavar = "FLOAT"),
  make_option(c("--palindromic-threshold"), type = "double", default = 0.45,
              help = "Palindromic SNP AF threshold [default: %default]", metavar = "FLOAT"),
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
cat("Job 06: Submit eQTL Harmonization\n")
cat("================================================================\n\n")

# Read manifest
manifest <- read.csv(opt$manifest, stringsAsFactors = FALSE)
cat(sprintf("Loaded manifest: %d combinations\n", nrow(manifest)))

# Filter out combinations without eQTL files
manifest <- manifest[!is.na(manifest$eqtl_file_id), ]
cat(sprintf("With eQTL data: %d combinations\n", nrow(manifest)))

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
log_file <- sprintf("harmonization_submission_%s_%s.csv", timestamp, chr_label)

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
cat("Submitting harmonization jobs\n")
cat("================================================================\n\n")

cat(sprintf("Total combinations: %d\n", nrow(manifest)))
cat(sprintf("Genotypes source: %s\n", opt$genotypes))
cat(sprintf("Destination: %s\n", opt$destination))
cat(sprintf("Instance type: %s\n", opt$`instance-type`))
cat(sprintf("AF threshold: %g\n", opt$`af-threshold`))
cat(sprintf("Palindromic threshold: %g\n", opt$`palindromic-threshold`))
cat("\n")

# Submit jobs
for (i in 1:nrow(manifest)) {
  gene <- manifest$gene[i]
  cell <- manifest$cell_type[i]
  chr <- manifest$chromosome[i]
  eqtl_id <- manifest$eqtl_file_id[i]
  combo <- sprintf("%s_%s", gene, cell)

  format_dx_file <- function(value) {
    if (is.na(value) || value == "") {
      return(NA_character_)
    }
    if (grepl("^(file-|record-|project-)", value)) {
      return(value)
    }
    project_id <- Sys.getenv("DX_PROJECT_CONTEXT_ID", "")
    if (project_id == "") {
      stop("DX_PROJECT_CONTEXT_ID not set; unable to resolve relative path: ", value)
    }
    path <- value
    if (!startsWith(path, "/")) {
      path <- paste0("/", path)
    }
    sprintf("%s:%s", project_id, path)
  }

  eqtl_input <- format_dx_file(eqtl_id)

  cat(sprintf("[%d/%d] %s (chr%s)... ", i, nrow(manifest), combo, chr))

  # Construct paths
  bim_file <- sprintf("%s/chr%s/%s_%s.bim", opt$genotypes, chr, gene, cell)
  freq_file <- sprintf("%s/chr%s/%s_%s_freq.afreq", opt$genotypes, chr, gene, cell)
  dest_path <- sprintf("%s/chr%s", opt$destination, chr)

  # Build dx run command
  dx_cmd <- sprintf(
    "dx run /jobs/parkukb_v2_harmonize_eqtl -ieqtl_file='%s' -ibim_file='%s' -ifreq_file='%s' -igene='%s' -icell_type='%s' -ichromosome='%s' -iaf_threshold=%g -ipalindromic_threshold=%g --destination='%s/' --instance-type=%s --name='harmonize_%s' --brief --yes",
    eqtl_input, bim_file, freq_file, gene, cell, chr, opt$`af-threshold`, opt$`palindromic-threshold`, dest_path, opt$`instance-type`, combo
  )

  # Submit job
  result <- tryCatch({
    job_id <- system(dx_cmd, intern = TRUE)
    if (length(job_id) > 0 && grepl("^job-", job_id[1])) {
      job_id <- trimws(job_id[1])
      cat(sprintf("%s\n", job_id))
      list(status = "submitted", job_id = job_id)
    } else {
      cat("failed (unexpected output)\n")
      list(status = "failed", job_id = NA)
    }
  }, error = function(e) {
    cat(sprintf("failed (%s)\n", e$message))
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
  cat(sprintf("  dx find jobs --name 'harmonize_*' --created-after=-1h\n\n"))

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
