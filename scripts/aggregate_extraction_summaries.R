#!/usr/bin/env Rscript
################################################################################
# Aggregate Genotype Extraction Summaries
#
# Downloads extraction_summary.txt files from completed jobs and creates
# a PHI-free aggregate summary suitable for notebooks and visualization.
#
# Usage:
#   Rscript aggregate_extraction_summaries.R [--output-file FILE]
#
# Output:
#   - CSV with per-combination extraction statistics (NO PHI)
#   - Includes: gene, cell_type, chromosome, SNP count, extraction time
#   - Saves to data/final/public/extraction_summary_v1.0.csv
#
################################################################################

library(dplyr)
library(readr)
library(stringr)
library(purrr)

# Parse command line arguments
args <- commandArgs(trailingOnly = TRUE)
output_file <- "data/final/public/extraction_summary_v1.0.csv"

if (length(args) > 0 && args[1] == "--output-file") {
  output_file <- args[2]
}

cat("================================================================================\n")
cat("Genotype Extraction Summary Aggregation\n")
cat("================================================================================\n\n")

# Find all completed extraction jobs
cat("Finding completed genotype extraction jobs...\n")
jobs_json <- system2("dx", c("find", "jobs",
                              "--name", "parkukb_extract_target_genotypes*",
                              "--state", "done",
                              "--json"),
                     stdout = TRUE)

if (length(jobs_json) == 0) {
  cat("No completed jobs found.\n")
  quit(status = 0)
}

jobs <- jsonlite::fromJSON(paste(jobs_json, collapse = "\n"))

cat(sprintf("Found %d completed jobs\n\n", nrow(jobs)))

# Function to parse extraction summary text file
parse_extraction_summary <- function(summary_text) {
  # Extract key metrics using regex
  combination <- str_match(summary_text, "Combination: (.+)")[,2]
  gene <- str_match(summary_text, "Gene: (.+)")[,2]
  cell_type <- str_match(summary_text, "Cell Type: (.+)")[,2]
  chromosome <- str_match(summary_text, "Chromosome: (\\S+)")[,2]
  gene_pos <- str_match(summary_text, "Gene Position: (\\S+)")[,2]
  window_pos <- str_match(summary_text, "Window Position: (\\S+)")[,2]
  window_size_kb <- as.numeric(str_match(summary_text, "Window Size: (\\d+) kb")[,2])
  snps_extracted <- as.numeric(str_match(summary_text, "SNPs Extracted: (\\d+)")[,2])
  samples <- as.numeric(str_match(summary_text, "Samples: (\\d+)")[,2])
  extraction_time <- as.numeric(str_match(summary_text, "Extraction Time: (\\d+) seconds")[,2])

  tibble(
    combination = combination,
    gene = gene,
    cell_type = cell_type,
    chromosome = chromosome,
    gene_position = gene_pos,
    window_position = window_pos,
    window_size_kb = window_size_kb,
    snps_extracted = snps_extracted,
    samples = samples,
    extraction_time_sec = extraction_time
  )
}

# Download and parse each summary file
cat("Downloading and parsing extraction summaries...\n")

summaries <- map_dfr(1:nrow(jobs), function(i) {
  job_id <- jobs$id[i]

  # Get job details to find extraction_summary output
  job_desc <- system2("dx", c("describe", job_id, "--json"), stdout = TRUE)
  job_info <- jsonlite::fromJSON(paste(job_desc, collapse = "\n"))

  # Check if extraction_summary exists
  if (is.null(job_info$output$extraction_summary)) {
    cat(sprintf("  [%d/%d] %s: No extraction_summary output\n", i, nrow(jobs), job_id))
    return(NULL)
  }

  summary_file_id <- job_info$output$extraction_summary$`$dnanexus_link`

  # Download summary to temp file
  temp_file <- tempfile(fileext = ".txt")
  system2("dx", c("download", summary_file_id, "-o", temp_file),
          stdout = FALSE, stderr = FALSE)

  # Read and parse
  summary_text <- readLines(temp_file, warn = FALSE)
  summary_text <- paste(summary_text, collapse = "\n")

  result <- parse_extraction_summary(summary_text)

  cat(sprintf("  [%d/%d] %s: %s (%d SNPs)\n",
              i, nrow(jobs), job_id, result$combination, result$snps_extracted))

  # Clean up
  unlink(temp_file)

  result
})

cat("\n")

# Filter out any NULL results
summaries <- summaries |>
  filter(!is.na(gene))

cat(sprintf("Successfully parsed %d extraction summaries\n\n", nrow(summaries)))

# Add derived metrics
summaries <- summaries |>
  mutate(
    snp_density = snps_extracted / window_size_kb,  # SNPs per kb
    extraction_rate = snps_extracted / extraction_time_sec  # SNPs per second
  )

# Save to CSV (PHI-free aggregate data)
cat(sprintf("Saving to: %s\n", output_file))
write_csv(summaries, output_file)

cat("\n")

# Print summary statistics
cat("================================================================================\n")
cat("Summary Statistics\n")
cat("================================================================================\n\n")

cat("Overall:\n")
cat(sprintf("  Total Combinations: %d\n", nrow(summaries)))
cat(sprintf("  Total SNPs Extracted: %s\n", format(sum(summaries$snps_extracted), big.mark = ",")))
cat(sprintf("  Median SNPs per Gene: %d\n", median(summaries$snps_extracted)))
cat(sprintf("  Mean Extraction Time: %.1f seconds\n", mean(summaries$extraction_time_sec)))
cat("\n")

cat("SNP Counts:\n")
cat(sprintf("  Min: %d\n", min(summaries$snps_extracted)))
cat(sprintf("  Q1: %d\n", quantile(summaries$snps_extracted, 0.25)))
cat(sprintf("  Median: %d\n", median(summaries$snps_extracted)))
cat(sprintf("  Q3: %d\n", quantile(summaries$snps_extracted, 0.75)))
cat(sprintf("  Max: %d\n", max(summaries$snps_extracted)))
cat("\n")

# By chromosome
cat("By Chromosome:\n")
summaries |>
  group_by(chromosome) |>
  summarize(
    n_genes = n(),
    total_snps = sum(snps_extracted),
    mean_snps = mean(snps_extracted),
    .groups = "drop"
  ) |>
  arrange(as.numeric(gsub("[^0-9]", "", chromosome))) |>
  mutate(across(where(is.numeric), ~format(., big.mark = ","))) |>
  print(n = Inf)

cat("\n")

# Genes with fewest SNPs
cat("Genes with Fewest SNPs (potential issues):\n")
summaries |>
  arrange(snps_extracted) |>
  select(gene, cell_type, chromosome, snps_extracted) |>
  head(10) |>
  print()

cat("\n")
cat("Aggregation complete!\n")
cat("================================================================================\n")
