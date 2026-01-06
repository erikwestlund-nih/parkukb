#!/usr/bin/env Rscript
################################################################################
# Regenerate eQTL Processing Summary
#
# This script regenerates the summary statistics that failed due to the
# column name mismatch (snp_count vs eqtl_snp_count)
################################################################################

# Read the manifest
MANIFEST_FILE <- "data/source/public/eqtl_processed/processing_manifest.csv"

cat("================================================================\n")
cat("eQTL Processing Summary (Regenerated)\n")
cat("================================================================\n\n")

# Load manifest
all_results <- read.csv(MANIFEST_FILE, stringsAsFactors = FALSE)

cat(sprintf("Total gene-cell combinations: %d\n", nrow(all_results)))
cat(sprintf("Total SNPs across all files: %s\n", format(sum(all_results$eqtl_snp_count), big.mark = ",")))
cat(sprintf("Mean SNPs per combination: %.1f\n", mean(all_results$eqtl_snp_count)))
cat(sprintf("Median SNPs per combination: %d\n", median(all_results$eqtl_snp_count)))
cat(sprintf("\nManifest: %s\n", MANIFEST_FILE))

# Cell type summary
cell_summary <- aggregate(eqtl_snp_count ~ cell_type, data = all_results,
                          FUN = function(x) c(n_genes = length(x), total_snps = sum(x)))
cell_summary <- data.frame(
  cell_type = cell_summary$cell_type,
  n_genes = cell_summary$eqtl_snp_count[, "n_genes"],
  total_snps = cell_summary$eqtl_snp_count[, "total_snps"],
  stringsAsFactors = FALSE
)
cell_summary <- cell_summary[order(-cell_summary$total_snps), ]

cat("\n================================================================\n")
cat("Summary by Cell Type\n")
cat("================================================================\n\n")
print(cell_summary, row.names = FALSE)

cat("\n================================================================\n")
cat("File Distribution\n")
cat("================================================================\n\n")
cat(sprintf("Total processed files: %d\n", nrow(all_results)))
cat(sprintf("Total disk space: %.2f MB\n", sum(all_results$file_size_bytes) / 1024 / 1024))
cat(sprintf("Mean file size: %.2f KB\n", mean(all_results$file_size_bytes) / 1024))
cat(sprintf("Median file size: %.2f KB\n", median(all_results$file_size_bytes) / 1024))

cat("\n================================================================\n")
cat("Next Steps\n")
cat("================================================================\n\n")
cat("1. Review processing manifest and summary notebook\n")
cat("2. Generate Job 03 manifest (generate_manifest.R)\n")
cat("3. Upload files to DNAnexus with hash verification\n")
