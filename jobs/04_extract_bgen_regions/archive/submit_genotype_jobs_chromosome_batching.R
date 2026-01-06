#!/usr/bin/env Rscript
################################################################################
# Submit Genotype Extraction Jobs
#
# Submits swiss-army-knife jobs for genotype extraction and formatting,
# batched by chromosome.
#
# Usage:
#   Rscript submit_genotype_jobs.R [--test|--production]
#
# Modes:
#   --test: Submit chr19 only (has APOE and other genes)
#   --production: Submit all 22 chromosomes
################################################################################

library(dplyr)
library(readr)
library(glue)

# Configuration
MANIFEST_PATH <- "data/final/public/gene_cell_manifest_v1.0.csv"
MANIFEST_FILE_ID <- "file-J3z6830JzG9G5BxzZ3Jqq1Pk"  # Upload manifest first
BUILD_SCRIPT <- "jobs/04_extract_and_format_genotypes/src/build_extraction_commands.R"
INSTANCE_TYPE <- "mem1_ssd2_v2_x8"  # 600 GB SSD
DESTINATION_BASE <- "/genotype_extraction"

# BGEN file paths in Dispensed Database
get_bgen_paths <- function(chromosome) {
  # Format chromosome for UKBB file naming (no zero-padding)
  # UKBB uses: c1, c2, c19, cX, cY, cXY
  chr_formatted <- chromosome  # Use as-is: 1, 2, 19, X, Y, XY

  base_path <- "/Bulk/Imputation/UKB imputation from genotype"
  bgen_file <- sprintf("ukb22828_c%s_b0_v3.bgen", chr_formatted)
  bgi_file <- sprintf("ukb22828_c%s_b0_v3.bgen.bgi", chr_formatted)

  list(
    bgen = file.path(base_path, bgen_file),
    bgi = file.path(base_path, bgi_file)
  )
}

# Submit job for one chromosome
submit_chromosome_job <- function(chromosome, manifest, dry_run = FALSE) {
  cat(sprintf("\n=== Chromosome %s ===\n", chromosome))

  # Filter manifest to this chromosome
  chr_genes <- manifest |>
    filter(chromosome == !!chromosome)

  n_combos <- nrow(chr_genes)

  if (n_combos == 0) {
    cat(sprintf("  No genes on chromosome %s, skipping\n", chromosome))
    return(NULL)
  }

  cat(sprintf("  Combinations: %d\n", n_combos))
  cat(sprintf("  Genes: %s\n",
              paste(unique(chr_genes$gene), collapse = ", ")))

  # Generate extraction commands
  cmd_result <- system2(
    "Rscript",
    args = c(BUILD_SCRIPT, MANIFEST_PATH, chromosome),
    stdout = TRUE,
    stderr = TRUE
  )

  if (!is.null(attr(cmd_result, "status"))) {
    stop(sprintf("Failed to generate commands for chr%s", chromosome))
  }

  extraction_script <- paste(cmd_result, collapse = "\n")

  # Get BGEN paths
  paths <- get_bgen_paths(chromosome)

  # Build dx run command
  dx_cmd <- glue::glue(
    'dx run swiss-army-knife \\
      -iin="{paths$bgen}" \\
      -iin="{paths$bgi}" \\
      -icmd=\'{extraction_script}\' \\
      --instance-type={INSTANCE_TYPE} \\
      --destination="{DESTINATION_BASE}/chr{chromosome}/" \\
      --name="extract_chr{chromosome}" \\
      --yes'
  )

  if (dry_run) {
    cat("\n  Would submit:\n")
    cat("  ", gsub("\n", "\n  ", dx_cmd), "\n")
    return(list(
      chromosome = chromosome,
      n_combos = n_combos,
      job_id = "dry-run"
    ))
  }

  # Submit job
  cat("  Submitting job...\n")

  # Escape single quotes in the extraction script for shell command
  escaped_script <- gsub("'", "'\\\\''", extraction_script)

  # Build full dx command with properly quoted script
  dx_command <- sprintf(
    "dx run swiss-army-knife -iin='%s' -iin='%s' -icmd='%s' --instance-type=%s --destination='%s/chr%s/' --name='extract_chr%s' --yes",
    paths$bgen,
    paths$bgi,
    escaped_script,
    INSTANCE_TYPE,
    DESTINATION_BASE,
    chromosome,
    chromosome
  )

  # Execute using system() with shell=TRUE to handle complex quoting
  job_output <- system(dx_command, intern = TRUE)

  # Extract job ID
  job_id <- sub(".*Job ID: ([^ ]+).*", "\\1",
                paste(job_output, collapse = " "))

  cat(sprintf("  Job ID: %s\n", job_id))

  list(
    chromosome = chromosome,
    n_combos = n_combos,
    job_id = job_id
  )
}

# Main function
main <- function(args) {
  # Parse arguments
  mode <- if (length(args) > 0) args[1] else "--test"

  if (!mode %in% c("--test", "--production")) {
    cat("Usage: Rscript submit_genotype_jobs.R [--test|--production]\n")
    cat("\n")
    cat("Modes:\n")
    cat("  --test       Submit chr19 only (default)\n")
    cat("  --production Submit all 22 chromosomes\n")
    quit(status = 1)
  }

  cat("================================================================\n")
  cat("Genotype Extraction Job Submission\n")
  cat("================================================================\n")
  cat(sprintf("Mode: %s\n", mode))
  cat(sprintf("Manifest: %s\n", MANIFEST_PATH))
  cat("\n")

  # Load manifest
  manifest <- readr::read_csv(MANIFEST_PATH, show_col_types = FALSE)

  cat(sprintf("Total combinations in manifest: %d\n", nrow(manifest)))
  cat(sprintf("Unique genes: %d\n", n_distinct(manifest$gene)))
  cat(sprintf("Unique chromosomes: %d\n", n_distinct(manifest$chromosome)))
  cat("\n")

  # Determine chromosomes to process
  if (mode == "--test") {
    chromosomes <- "19"  # Has APOE and other genes
    cat("Test mode: Processing chr19 only\n")
  } else {
    # Get all unique chromosomes from manifest
    chromosomes <- manifest |>
      pull(chromosome) |>
      unique() |>
      sort()
    cat(sprintf("Production mode: Processing %d chromosomes\n", length(chromosomes)))
  }

  cat("\nChromosome distribution:\n")
  manifest |>
    filter(chromosome %in% chromosomes) |>
    count(chromosome, sort = TRUE) |>
    print()

  # Estimate cost
  n_jobs <- length(chromosomes)
  cost_per_job <- 0.02
  total_cost <- n_jobs * cost_per_job

  cat("\n")
  cat("Cost estimate:\n")
  cat(sprintf("  Jobs: %d\n", n_jobs))
  cat(sprintf("  Cost per job: £%.2f\n", cost_per_job))
  cat(sprintf("  Total cost: £%.2f\n", total_cost))
  cat("\n")

  # Confirm submission
  if (interactive()) {
    response <- readline("Proceed with submission? (yes/no): ")
    if (tolower(response) != "yes") {
      cat("Submission cancelled\n")
      return(invisible(NULL))
    }
  }

  # Submit jobs
  cat("\n")
  cat("Submitting jobs...\n")
  cat("================================================================\n")

  results <- list()
  for (chr in chromosomes) {
    result <- submit_chromosome_job(chr, manifest, dry_run = FALSE)
    if (!is.null(result)) {
      results[[chr]] <- result
    }
    Sys.sleep(1)  # Rate limiting
  }

  # Summary
  cat("\n")
  cat("================================================================\n")
  cat("Submission Summary\n")
  cat("================================================================\n")

  results_df <- bind_rows(results)

  cat(sprintf("Jobs submitted: %d\n", nrow(results_df)))
  cat(sprintf("Total combinations: %d\n", sum(results_df$n_combos)))
  cat(sprintf("Estimated cost: £%.2f\n", total_cost))
  cat("\n")

  cat("Job IDs:\n")
  print(results_df, n = 100)

  # Save submission log
  log_file <- sprintf("genotype_extraction_submission_%s.csv",
                      format(Sys.time(), "%Y%m%d_%H%M%S"))
  readr::write_csv(results_df, log_file)
  cat(sprintf("\nSubmission log saved: %s\n", log_file))

  # Monitoring command
  cat("\n")
  cat("Monitor jobs with:\n")
  cat(sprintf("  bash scripts/monitor_genotype_jobs.sh %s\n", log_file))
  cat("\n")

  invisible(results_df)
}

# Execute
if (!interactive()) {
  args <- commandArgs(trailingOnly = TRUE)
  main(args)
}
