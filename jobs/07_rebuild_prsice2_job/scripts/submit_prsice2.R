#!/usr/bin/env Rscript
# Submit Job 07: PRSice2 scoring for harmonised weight sets

library(optparse)

option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = NULL,
              help = "Chromosome to process (1-22, X, Y, or 'all')", metavar = "CHR"),
  make_option(c("-m", "--manifest"), type = "character",
              default = "data/final/public/gene_cell_manifest_v1.0.csv",
              help = "Gene-cell manifest CSV [default: %default]", metavar = "FILE"),
  make_option(c("-g", "--genotypes"), type = "character",
              default = "/outputs/formatted_genotypes",
              help = "Location of Job 05 PLINK outputs [default: %default]", metavar = "PATH"),
  make_option(c("-w", "--weights"), type = "character",
              default = "/outputs/harmonized_weights",
              help = "Location of Job 06 harmonised weights [default: %default]", metavar = "PATH"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/prsice2_scores",
              help = "Destination folder for PRSice2 outputs [default: %default]", metavar = "PATH"),
  make_option(c("-i", "--instance-type"), type = "character",
              default = "mem2_ssd1_v2_x16",
              help = "DNAnexus instance type [default: %default]", metavar = "TYPE"),
  make_option(c("--prsice-version"), type = "character", default = "2.3.5",
              help = "PRSice2 version tag to download [default: %default]", metavar = "VER"),
  make_option(c("--clump-kb"), type = "integer", default = 250,
              help = "Clumping window (kb) [default: %default]", metavar = "INT"),
  make_option(c("--clump-r2"), type = "double", default = 0.1,
              help = "Clumping r^2 threshold [default: %default]", metavar = "FLOAT"),
  make_option(c("--clump-p1"), type = "double", default = 1.0,
              help = "Clumping p1 threshold [default: %default]", metavar = "FLOAT"),
  make_option(c("--clump-p2"), type = "double", default = 1.0,
              help = "Clumping p2 threshold [default: %default]", metavar = "FLOAT"),
  make_option(c("--p-thresholds"), type = "character",
              default = "5e-8,1e-6,1e-4,0.001,0.01,0.05,0.1,0.5,1",
              help = "Comma-separated PRS thresholds [default: %default]", metavar = "LIST"),
  make_option(c("--threads"), type = "integer", default = 4,
              help = "Thread count per job [default: %default]", metavar = "INT"),
  make_option(c("-t", "--test"), action = "store_true", default = FALSE,
              help = "Test mode (chr19 APOE/AKT2/KEAP1 only)")
)

opt_parser <- OptionParser(option_list = option_list)
opt <- parse_args(opt_parser)

if (is.null(opt$chromosome)) {
  stop("Error: --chromosome is required (1-22, X, Y, or 'all')")
}

if (!file.exists(opt$manifest)) {
  stop(sprintf("Error: Manifest file not found: %s", opt$manifest))
}

cat("================================================================\n")
cat("Job 07: Submit PRSice2 Scoring\n")
cat("================================================================\n\n")

manifest <- read.csv(opt$manifest, stringsAsFactors = FALSE)
cat(sprintf("Loaded manifest: %d combinations\n", nrow(manifest)))

# Only retain combinations with eQTL data (weight files will exist for these)
manifest <- manifest[!is.na(manifest$eqtl_file_id), ]
cat(sprintf("With eQTL data: %d combinations\n", nrow(manifest)))

if (opt$chromosome != "all") {
  manifest <- manifest[manifest$chromosome == opt$chromosome, ]
  cat(sprintf("Filtered to chromosome %s: %d combinations\n", opt$chromosome, nrow(manifest)))
}

if (opt$test) {
  test_genes <- c("APOE", "AKT2", "KEAP1")
  manifest <- manifest[manifest$gene %in% test_genes, ]
  cat(sprintf("Test mode: filtered to %s (%d combos)\n",
              paste(test_genes, collapse = ", "), nrow(manifest)))
}

if (nrow(manifest) == 0) {
  stop("Error: No combinations to submit after filtering")
}

if (system("dx --version", ignore.stdout = TRUE, ignore.stderr = TRUE) != 0) {
  stop("Error: dx CLI not found. Install dx-toolkit in the active environment.")
}

cat("\n================================================================\n")
cat("Submission Parameters\n")
cat("================================================================\n\n")
cat(sprintf("Chromosome: %s\n", opt$chromosome))
cat(sprintf("Genotype folder: %s\n", opt$genotypes))
cat(sprintf("Weights folder: %s\n", opt$weights))
cat(sprintf("Destination: %s\n", opt$destination))
cat(sprintf("Instance type: %s\n", opt$`instance-type`))
cat(sprintf("PRSice version: %s\n", opt$`prsice-version`))
cat(sprintf("Clump kb / r2: %d / %.2f\n", opt$`clump-kb`, opt$`clump-r2`))
cat(sprintf("Clump p1/p2: %.3g / %.3g\n", opt$`clump-p1`, opt$`clump-p2`))
cat(sprintf("Thresholds: %s\n", opt$`p-thresholds`))
cat(sprintf("Threads: %d\n\n", opt$threads))

timestamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
chr_label <- if (opt$chromosome == "all") "all" else paste0("chr", opt$chromosome)
if (opt$test) chr_label <- paste0(chr_label, "_test")
log_file <- sprintf("prsice2_submission_%s_%s.csv", timestamp, chr_label)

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
cat("Submitting PRSice2 jobs\n")
cat("================================================================\n\n")

for (i in seq_len(nrow(manifest))) {
  gene <- manifest$gene[i]
  cell <- manifest$cell_type[i]
  chr <- manifest$chromosome[i]
  combo <- sprintf("%s_%s", gene, cell)

  weight_path <- sprintf("%s/chr%s/%s_%s_weights.txt", opt$weights, chr, gene, cell)
  bed_path <- sprintf("%s/chr%s/%s_%s.bed", opt$genotypes, chr, gene, cell)
  bim_path <- sprintf("%s/chr%s/%s_%s.bim", opt$genotypes, chr, gene, cell)
  fam_path <- sprintf("%s/chr%s/%s_%s.fam", opt$genotypes, chr, gene, cell)
  dest_path <- sprintf("%s/chr%s", opt$destination, chr)

  cat(sprintf("[%d/%d] %s (chr%s)... ", i, nrow(manifest), combo, chr))

  dx_cmd <- sprintf(
    paste(
      "dx run /jobs/parkukb_v2_prsice2",
      "-iweight_file=\"%s\"",
      "-ibed_file=\"%s\"",
      "-ibim_file=\"%s\"",
      "-ifam_file=\"%s\"",
      "-igene=\"%s\"",
      "-icell_type=\"%s\"",
      "-ichromosome=\"%s\"",
      "-iprsice_version=\"%s\"",
      "-iclump_kb=%d",
      "-iclump_r2=%g",
      "-iclump_p1=%g",
      "-iclump_p2=%g",
      "-ipvalue_thresholds=\"%s\"",
      "-ithreads=%d",
      "--destination=\"%s/\"",
      "--instance-type=%s",
      "--name='prsice2_%s'",
      "--brief --yes"
    ),
    weight_path,
    bed_path,
    bim_path,
    fam_path,
    gene,
    cell,
    chr,
    opt$`prsice-version`,
    opt$`clump-kb`,
    opt$`clump-r2`,
    opt$`clump-p1`,
    opt$`clump-p2`,
    opt$`p-thresholds`,
    opt$threads,
    dest_path,
    opt$`instance-type`,
    combo
  )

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

cat("\n================================================================\n")
cat("Submission summary\n")
cat("================================================================\n\n")
cat(sprintf("Submitted: %d\n", sum(submissions$status == "submitted")))
cat(sprintf("Failed: %d\n", sum(submissions$status != "submitted")))
cat(sprintf("Log file: %s\n\n", log_file))

write.csv(submissions, file = log_file, row.names = FALSE)

cat("Done.\n")
