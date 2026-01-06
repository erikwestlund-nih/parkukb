#!/usr/bin/env Rscript
################################################################################
# Submit Genotype Extraction Jobs to DNAnexus
#
# This script submits extraction jobs for all gene-cell combinations in the
# manifest, with support for test runs and production batches.
#
# Usage:
#   # Test run (3 genes × 3 cells = 9 jobs)
#   Rscript scripts/submit_genotype_extraction.R --test
#
#   # Production run (all 935 combinations)
#   Rscript scripts/submit_genotype_extraction.R --production
#
#   # Custom subset
#   Rscript scripts/submit_genotype_extraction.R --genes APOE,SNCA --cells Microglia,Astrocyte
#
# Prerequisites:
#   1. Job 03 manifest must exist
#   2. Job 04 applet must be built on DNAnexus
#   3. dx CLI authenticated to UK Biobank project
#
################################################################################

suppressPackageStartupMessages({
  library(framework)
  library(dplyr)
  library(readr)
})

scaffold()

# Parse command line arguments
args <- commandArgs(trailingOnly = TRUE)

# Configuration
MANIFEST_FILE <- config("data.final.public.gene_cell_manifest.path")
APPLET_NAME <- "parkukb_extract_target_genotypes"
PROJECT_PATH <- "/genotype_extraction"
DX_PROJECT <- Sys.getenv("DX_PROJECT_CONTEXT_ID", "")

# Parse arguments
run_mode <- "custom"
test_mode <- FALSE
production_mode <- FALSE
selected_genes <- NULL
selected_cells <- NULL

if (length(args) > 0) {
  if ("--test" %in% args) {
    test_mode <- TRUE
    run_mode <- "test"
  } else if ("--production" %in% args) {
    production_mode <- TRUE
    run_mode <- "production"
  }

  # Parse custom gene/cell lists
  gene_idx <- which(args == "--genes")
  if (length(gene_idx) > 0 && length(args) > gene_idx) {
    selected_genes <- strsplit(args[gene_idx + 1], ",")[[1]]
  }

  cell_idx <- which(args == "--cells")
  if (length(cell_idx) > 0 && length(args) > cell_idx) {
    selected_cells <- strsplit(args[cell_idx + 1], ",")[[1]]
  }
}

cat("================================================================\n")
cat("DNAnexus Genotype Extraction Job Submission\n")
cat("================================================================\n\n")

cat("Configuration:\n")
cat(sprintf("  Run Mode: %s\n", run_mode))
cat(sprintf("  Manifest: %s\n", MANIFEST_FILE))
cat(sprintf("  Applet: %s\n", APPLET_NAME))
cat(sprintf("  Destination: %s\n", PROJECT_PATH))
cat("\n")

# Verify environment
if (nchar(DX_PROJECT) == 0) {
  stop("Not in DNAnexus environment. Run 'dx select' to choose project.")
}

cat(sprintf("DNAnexus Project: %s\n", DX_PROJECT))
cat("\n")

# Load manifest
cat("Loading manifest...\n")
if (!file.exists(MANIFEST_FILE)) {
  stop(sprintf("Manifest file not found: %s\n", MANIFEST_FILE))
}

manifest <- read_csv(MANIFEST_FILE, show_col_types = FALSE)
cat(sprintf("  Loaded %d total combinations\n", nrow(manifest)))
cat("\n")

# Filter manifest based on run mode
if (test_mode) {
  # Test mode: 3 genes × 3 cells
  cat("Test Mode: Selecting 3 genes × 3 cells\n")

  # Get 3 genes with good eQTL coverage
  test_genes <- manifest %>%
    filter(!is.na(eqtl_file_id)) %>%
    group_by(gene) %>%
    summarize(n_cells = n(), .groups = "drop") %>%
    arrange(desc(n_cells)) %>%
    head(3) %>%
    pull(gene)

  # Get 3 most common cell types
  test_cells <- manifest %>%
    filter(gene %in% test_genes) %>%
    count(cell_type, sort = TRUE) %>%
    head(3) %>%
    pull(cell_type)

  manifest <- manifest %>%
    filter(gene %in% test_genes, cell_type %in% test_cells)

  cat(sprintf("  Genes: %s\n", paste(test_genes, collapse = ", ")))
  cat(sprintf("  Cells: %s\n", paste(test_cells, collapse = ", ")))

} else if (production_mode) {
  cat("Production Mode: All combinations with eQTL data\n")
  manifest <- manifest %>% filter(!is.na(eqtl_file_id))

} else {
  # Custom mode
  if (!is.null(selected_genes)) {
    cat(sprintf("Filtering to genes: %s\n", paste(selected_genes, collapse = ", ")))
    manifest <- manifest %>% filter(gene %in% selected_genes)
  }

  if (!is.null(selected_cells)) {
    cat(sprintf("Filtering to cells: %s\n", paste(selected_cells, collapse = ", ")))
    manifest <- manifest %>% filter(cell_type %in% selected_cells)
  }

  # Only process combinations with eQTL data
  manifest <- manifest %>% filter(!is.na(eqtl_file_id))
}

cat(sprintf("\nFiltered to %d combinations\n", nrow(manifest)))
cat("\n")

if (nrow(manifest) == 0) {
  stop("No combinations to process after filtering")
}

# Summary statistics
cat("Job Summary:\n")
cat(sprintf("  Total Jobs: %d\n", nrow(manifest)))
cat(sprintf("  Unique Genes: %d\n", length(unique(manifest$gene))))
cat(sprintf("  Unique Cells: %d\n", length(unique(manifest$cell_type))))
cat("\n")

# Cost estimation (based on v1 production metrics)
cost_per_job <- 0.0042  # £0.0042 per 2-minute job
total_cost <- nrow(manifest) * cost_per_job
cat("Estimated Cost:\n")
cat(sprintf("  Per Job: £%.4f\n", cost_per_job))
cat(sprintf("  Total: £%.2f\n", total_cost))
cat("\n")

# Confirm submission
cat("Ready to submit jobs.\n")
if (interactive()) {
  response <- readline(prompt = "Continue? (yes/no): ")
  if (!tolower(response) %in% c("yes", "y")) {
    cat("Submission cancelled.\n")
    quit(status = 0)
  }
} else {
  cat("Non-interactive mode - proceeding with submission\n")
}
cat("\n")

# Upload manifest to DNAnexus
cat("Uploading manifest to DNAnexus...\n")
temp_manifest <- tempfile(fileext = ".csv")
write_csv(manifest, temp_manifest)

manifest_upload_cmd <- sprintf(
  "dx upload %s --destination %s/manifest.csv --brief",
  shQuote(temp_manifest),
  PROJECT_PATH
)

manifest_file_id <- system(manifest_upload_cmd, intern = TRUE)
cat(sprintf("  Manifest uploaded: %s\n", manifest_file_id))
cat("\n")

unlink(temp_manifest)

# Submit jobs
cat("Submitting extraction jobs...\n")
cat("\n")

job_ids <- character(nrow(manifest))
submission_log <- data.frame(
  combination = character(nrow(manifest)),
  gene = character(nrow(manifest)),
  cell_type = character(nrow(manifest)),
  job_id = character(nrow(manifest)),
  status = character(nrow(manifest)),
  stringsAsFactors = FALSE
)

for (i in seq_len(nrow(manifest))) {
  comb <- manifest$combination[i]
  gene <- manifest$gene[i]
  cell <- manifest$cell_type[i]

  cat(sprintf("[%d/%d] %s...\n", i, nrow(manifest), comb))

  # Build dx run command
  dx_cmd <- sprintf(
    "dx run %s -imanifest=%s -igene_cell_combination=%s --destination %s/%s/ --name %s --brief --yes",
    APPLET_NAME,
    manifest_file_id,
    shQuote(comb),
    PROJECT_PATH,
    comb,
    paste0("extract_", comb)
  )

  # Submit job
  tryCatch({
    job_id <- system(dx_cmd, intern = TRUE)
    job_ids[i] <- job_id
    submission_log$combination[i] <- comb
    submission_log$gene[i] <- gene
    submission_log$cell_type[i] <- cell
    submission_log$job_id[i] <- job_id
    submission_log$status[i] <- "submitted"

    cat(sprintf("  Job ID: %s\n", job_id))

  }, error = function(e) {
    cat(sprintf("  ERROR: %s\n", conditionMessage(e)))
    submission_log$combination[i] <- comb
    submission_log$gene[i] <- gene
    submission_log$cell_type[i] <- cell
    submission_log$job_id[i] <- NA_character_
    submission_log$status[i] <- "failed"
  })

  cat("\n")

  # Rate limiting (avoid overwhelming platform)
  if (i %% 50 == 0) {
    cat("Pausing for rate limiting...\n\n")
    Sys.sleep(2)
  }
}

# Save submission log
log_file <- sprintf("results/private/genotype_extraction_submission_%s.csv",
                   format(Sys.time(), "%Y%m%d_%H%M%S"))

dir.create(dirname(log_file), recursive = TRUE, showWarnings = FALSE)
write_csv(submission_log, log_file)

cat("================================================================\n")
cat("Submission Complete\n")
cat("================================================================\n\n")

# Summary
n_submitted <- sum(submission_log$status == "submitted")
n_failed <- sum(submission_log$status == "failed")

cat("Summary:\n")
cat(sprintf("  Submitted: %d\n", n_submitted))
cat(sprintf("  Failed: %d\n", n_failed))
cat(sprintf("  Total Cost (submitted): £%.2f\n", n_submitted * cost_per_job))
cat("\n")

cat("Outputs:\n")
cat(sprintf("  Submission Log: %s\n", log_file))
cat(sprintf("  DNAnexus Path: %s\n", PROJECT_PATH))
cat("\n")

cat("Monitoring:\n")
cat("  Check status: dx find jobs --state running\n")
cat("  Monitor job: dx watch <job-id>\n")
cat(sprintf("  Use: scripts/monitor_genotype_extraction.sh %s\n",
           basename(log_file)))
cat("\n")

if (n_failed > 0) {
  cat("WARNING: Some job submissions failed. Check log for details.\n")
  quit(status = 1)
}
