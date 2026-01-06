#!/usr/bin/env Rscript
#
# Test gene coordinate retrieval for the 85 druggable genome genes
#

# Source functions
source("functions/normalize_chromosome.R")
source("functions/get_gene_coordinates.R")

# Load gene list
gene_file <- "data/source/public/druggable_genome_genes.txt"
genes <- readLines(gene_file)
genes <- genes[nzchar(genes)]  # Remove empty lines

cat("Testing gene coordinate retrieval\n")
cat("==================================\n\n")
cat(sprintf("Gene list: %d genes from %s\n", length(genes), gene_file))
cat(sprintf("Genome build: hg19/GRCh37 (UK Biobank genotypes)\n\n"))

# Test 1: Get coordinates for first 5 genes
cat("Test 1: Retrieve coordinates for 5 test genes\n")
cat("-----------------------------------------------\n")
test_genes <- genes[1:5]
cat(sprintf("Genes: %s\n", paste(test_genes, collapse = ", ")))

tryCatch({
  coords_test <- get_primary_gene_coordinates(
    genes = test_genes,
    genome_build = "hg19",
    normalize_chr = TRUE,
    verbose = TRUE
  )

  cat("\nResults:\n")
  print(coords_test)
  cat("\nTest 1 PASSED\n\n")

}, error = function(e) {
  cat(sprintf("\nTest 1 FAILED: %s\n\n", e$message))
  stop(e)
})


# Test 2: Get coordinates for all 85 genes
cat("\nTest 2: Retrieve coordinates for all 85 genes\n")
cat("----------------------------------------------\n")

tryCatch({
  coords_all <- get_primary_gene_coordinates(
    genes = genes,
    genome_build = "hg19",
    normalize_chr = TRUE,
    verbose = TRUE
  )

  cat("\nSummary Statistics:\n")
  cat(sprintf("  Total genes queried: %d\n", length(genes)))
  cat(sprintf("  Genes found: %d\n", nrow(coords_all)))
  cat(sprintf("  Missing: %d\n", length(genes) - nrow(coords_all)))

  cat("\nChromosome distribution:\n")
  chr_table <- table(coords_all$chromosome)
  print(chr_table[order(-chr_table)])

  cat("\nFirst 10 genes:\n")
  print(head(coords_all, 10))

  cat("\nLast 10 genes:\n")
  print(tail(coords_all, 10))

  cat("\nTest 2 PASSED\n\n")

}, error = function(e) {
  cat(sprintf("\nTest 2 FAILED: %s\n\n", e$message))
  stop(e)
})


# Test 3: Save coordinates to data file
cat("\nTest 3: Save coordinates to data catalog\n")
cat("------------------------------------------\n")

output_file <- "data/source/public/druggable_genome_coordinates_hg19.csv"

tryCatch({
  write.csv(coords_all, output_file, row.names = FALSE, quote = TRUE)

  cat(sprintf("Saved to: %s\n", output_file))
  cat(sprintf("File size: %.1f KB\n", file.size(output_file) / 1024))

  # Verify file can be read back
  coords_verify <- read.csv(output_file, stringsAsFactors = FALSE)
  cat(sprintf("Verified: %d rows, %d columns\n", nrow(coords_verify), ncol(coords_verify)))

  cat("\nTest 3 PASSED\n\n")

}, error = function(e) {
  cat(sprintf("\nTest 3 FAILED: %s\n\n", e$message))
  stop(e)
})


# Summary
cat("\n==================================\n")
cat("ALL TESTS PASSED\n")
cat("==================================\n\n")

cat("Gene coordinates ready for manifest generation:\n")
cat(sprintf("  - Source: Ensembl BioMart GRCh37 archive\n"))
cat(sprintf("  - Genome build: hg19/GRCh37\n"))
cat(sprintf("  - Genes: %d/%d found\n", nrow(coords_all), length(genes)))
cat(sprintf("  - Chromosomes: %s\n", paste(sort(unique(coords_all$chromosome)), collapse = ", ")))
cat(sprintf("  - Output: %s\n", output_file))
cat("\n")
