#!/usr/bin/env Rscript
# Submit Job 08: LDpred2 scoring

suppressPackageStartupMessages({
  library(optparse)
  library(glue)
})

option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = NULL,
              help = "Chromosome to process (1-22, X, Y, or 'all')", metavar = "CHR"),
  make_option(c("-m", "--manifest"), type = "character",
              default = "data/final/public/gene_cell_manifest_v1.0.csv",
              help = "Gene-cell manifest CSV [default: %default]", metavar = "FILE"),
  make_option(c("-g", "--genotypes"), type = "character",
              default = "/outputs/formatted_genotypes",
              help = "Job 05 PLINK directory [default: %default]", metavar = "PATH"),
  make_option(c("-w", "--weights"), type = "character",
              default = "/outputs/harmonized_weights",
              help = "Job 06 harmonised weights [default: %default]", metavar = "PATH"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/ldpred2_scores",
              help = "Destination folder for LDpred2 outputs [default: %default]", metavar = "PATH"),
  make_option(c("-i", "--instance-type"), type = "character",
              default = "mem3_ssd1_v2_x32",
              help = "DNAnexus instance type [default: %default]", metavar = "TYPE"),
  make_option(c("--ld-reference-prefix"), type = "character", default = "",
              help = "Optional LD reference prefix/path [default: none]", metavar = "TEXT"),
  make_option(c("--ldpred2-grid"), type = "character", default = "auto",
              help = "LDpred2 grid specification (default: auto)", metavar = "TEXT"),
  make_option(c("--threads"), type = "integer", default = 8,
              help = "Thread count per job [default: %default]", metavar = "INT"),
  make_option(c("-t", "--test"), action = "store_true", default = FALSE,
              help = "Restrict to chr19 test trio (APOE, AKT2, KEAP1)")
)

opt_parser <- OptionParser(option_list = option_list)
opt <- parse_args(opt_parser)

if (is.null(opt$chromosome)) {
  stop("Error: --chromosome is required (1-22, X, Y, or 'all')")
}

if (!file.exists(opt$manifest)) {
  stop(glue("Error: Manifest file not found: {opt$manifest}"))
}

cat("================================================================\n")
cat("Job 08: Submit LDpred2 Scoring\n")
cat("================================================================\n\n")

manifest <- read.csv(opt$manifest, stringsAsFactors = FALSE)
cat(glue("Loaded manifest: {nrow(manifest)} combinations\n"))

manifest <- manifest[!is.na(manifest$eqtl_file_id), ]
cat(glue("With eQTL data: {nrow(manifest)} combinations\n"))

if (opt$chromosome != "all") {
  manifest <- manifest[manifest$chromosome == opt$chromosome, ]
  cat(glue("Filtered to chromosome {opt$chromosome}: {nrow(manifest)} combinations\n"))
}

if (opt$test) {
  test_genes <- c("APOE", "AKT2", "KEAP1")
  manifest <- manifest[manifest$gene %in% test_genes, ]
  cat(glue("Test mode: filtered to {paste(test_genes, collapse = ', ')} ({nrow(manifest)} combos)\n"))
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
cat(glue("Chromosome: {opt$chromosome}\n"))
cat(glue("Genotype folder: {opt$genotypes}\n"))
cat(glue("Weights folder: {opt$weights}\n"))
cat(glue("Destination: {opt$destination}\n"))
cat(glue("Instance type: {opt$`instance-type`}\n"))
cat(glue("LD reference prefix: {ifelse(opt$`ld-reference-prefix` == '', '<none>', opt$`ld-reference-prefix`)}\n"))
cat(glue("LDpred2 grid: {opt$`ldpred2-grid`}\n"))
cat(glue("Threads: {opt$threads}\n\n"))

timestamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
chr_label <- if (opt$chromosome == "all") "all" else paste0("chr", opt$chromosome)
if (opt$test) chr_label <- paste0(chr_label, "_test")
log_file <- glue("ldpred2_submission_{timestamp}_{chr_label}.csv")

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
cat("Submitting LDpred2 jobs\n")
cat("================================================================\n\n")

for (i in seq_len(nrow(manifest))) {
  gene <- manifest$gene[i]
  cell <- manifest$cell_type[i]
  chr <- manifest$chromosome[i]
  combo <- glue("{gene}_{cell}")

  weight_path <- glue("{opt$weights}/chr{chr}/{gene}_{cell}_weights.txt")
  bed_path <- glue("{opt$genotypes}/chr{chr}/{gene}_{cell}.bed")
  bim_path <- glue("{opt$genotypes}/chr{chr}/{gene}_{cell}.bim")
  fam_path <- glue("{opt$genotypes}/chr{chr}/{gene}_{cell}.fam")
  dest_path <- glue("{opt$destination}/chr{chr}")

  bed_input <- glue("-ibed_files=\"{bed_path}\"")
  bim_input <- glue("-ibim_files=\"{bim_path}\"")

  cat(glue("[{i}/{nrow(manifest)}] {combo} (chr{chr})... "))

  dx_cmd <- glue(
    paste(
      "dx run /jobs/parkukb_v2_ldpred2",
      "-iweight_file=\"{weight_path}\"",
      "{bed_input}",
      "{bim_input}",
      "-ifam_file=\"{fam_path}\"",
      "-igene=\"{gene}\"",
      "-icell_type=\"{cell}\"",
      "-ichromosomes=\"{chr}\"",
      "-ild_reference_prefix=\"{opt$`ld-reference-prefix`}\"",
      "-ildpred2_grid=\"{opt$`ldpred2-grid`}\"",
      "-inum_threads={opt$threads}",
      "--destination=\"{dest_path}/\"",
      "--instance-type={opt$`instance-type`}",
      "--name='ldpred2_{combo}'",
      "--brief --yes"
    )
  )

  result <- tryCatch({
    job_id <- system(dx_cmd, intern = TRUE)
    if (length(job_id) > 0 && grepl("^job-", job_id[1])) {
      job_id <- trimws(job_id[1])
      cat(glue("{job_id}\n"))
      list(status = "submitted", job_id = job_id)
    } else {
      cat("failed (unexpected output)\n")
      list(status = "failed", job_id = NA)
    }
  }, error = function(e) {
    cat(glue("failed ({e$message})\n"))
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
cat(glue("Submitted: {sum(submissions$status == 'submitted')}\n"))
cat(glue("Failed: {sum(submissions$status != 'submitted')}\n"))
cat(glue("Log file: {log_file}\n\n"))

write.csv(submissions, file = log_file, row.names = FALSE)

cat("Done.\n")
