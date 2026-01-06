#!/usr/bin/env Rscript
################################################################################
# Test eQTL Processing
#
# Quick test of process_eqtl_data() function with a small subset
################################################################################

# Source function
source("functions/process_eqtl_data.R")

cat("Testing eQTL Processing\n")
cat("=======================\n\n")

# Test with small subset
test_genes <- c("ABCB1", "APOE", "SNCA")
test_cells <- c("Ast", "Mic", "cd4nc")

cat(sprintf("Testing with %d genes × %d cell types\n", length(test_genes), length(test_cells)))
cat(sprintf("Genes: %s\n", paste(test_genes, collapse = ", ")))
cat(sprintf("Cells: %s\n\n", paste(test_cells, collapse = ", ")))

# Run processing
results <- process_eqtl_data(
  gene_list = test_genes,
  cell_types = test_cells,
  eqtl_source_dir = "data/source/private/eqtl_data",
  output_dir = "data/in_progress/private/eqtl_test",
  compute_hashes = TRUE
)

cat("\n")
cat("Results Summary:\n")
cat("================\n")
cat(sprintf("Combinations processed: %d\n", nrow(results)))
cat(sprintf("Total SNPs: %s\n", format(sum(results$eqtl_snp_count), big.mark = ",")))
cat(sprintf("Mean SNPs per combination: %.1f\n", mean(results$eqtl_snp_count)))
cat("\n")

cat("By Gene:\n")
gene_summary <- aggregate(eqtl_snp_count ~ gene, data = results, FUN = sum)
gene_summary <- gene_summary[order(-gene_summary$eqtl_snp_count), ]
print(gene_summary)
cat("\n")

cat("By Cell Type:\n")
cell_summary <- aggregate(eqtl_snp_count ~ cell_type, data = results, FUN = sum)
cell_summary <- cell_summary[order(-cell_summary$eqtl_snp_count), ]
print(cell_summary)
cat("\n")

cat("Sample of results:\n")
print(head(results[, c("gene", "cell_type", "eqtl_snp_count", "file_size_bytes")]))
cat("\n")

cat("MD5 hash sample:\n")
cat(sprintf("First hash: %s\n", results$md5_hash[1]))
cat("\n")

# Check one output file
test_file <- results$local_file_path[1]
if (file.exists(test_file)) {
  cat(sprintf("Checking output file: %s\n", basename(test_file)))
  test_data <- read.table(test_file, header = TRUE, sep = "\t", nrows = 5)
  cat("Columns:\n")
  print(names(test_data))
  cat("\nFirst few rows:\n")
  print(test_data)
} else {
  cat("Warning: Output file not found\n")
}

cat("\nTest complete!\n")
