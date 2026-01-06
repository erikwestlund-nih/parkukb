#!/usr/bin/env Rscript
#
# Create Mock eQTL Catalog for Testing
#
# This creates a mock eQTL file catalog to test manifest generation
# before running the actual catalog script on DNAnexus
#

# Load gene and cell type data
genes <- read.csv("data/source/public/druggable_genome_coordinates_hg19.csv", stringsAsFactors = FALSE)
cells <- read.csv("data/source/public/cell_types.csv", stringsAsFactors = FALSE)

cat("Creating mock eQTL catalog...\n")
cat(sprintf("Genes: %d\n", nrow(genes)))
cat(sprintf("Cell types: %d\n", nrow(cells)))

# Create all combinations
mock_catalog <- expand.grid(
  gene = genes$gene,
  cell_type = cells$cell_type,
  stringsAsFactors = FALSE
)

# Create mock filenames
mock_catalog$filename <- paste0(mock_catalog$gene, "_", mock_catalog$cell_type, "_sumstats.txt")

# Create mock file IDs (DNAnexus format)
set.seed(20241025)  # Reproducible
mock_catalog$file_id <- sprintf("file-J%dK%dZ%dX%d",
                                sample(1000:9999, nrow(mock_catalog), replace = TRUE),
                                sample(100:999, nrow(mock_catalog), replace = TRUE),
                                sample(100:999, nrow(mock_catalog), replace = TRUE),
                                sample(100:999, nrow(mock_catalog), replace = TRUE))

# Mock file sizes (10-500 KB)
mock_catalog$file_size <- sample(10000:500000, nrow(mock_catalog), replace = TRUE)

# Mock creation date
mock_catalog$created_date <- "2024-10-01"

# Simulate ~7% missing files (like v1 had 93% success rate)
# Randomly remove some combinations
n_to_remove <- round(0.07 * nrow(mock_catalog))
rows_to_remove <- sample(1:nrow(mock_catalog), n_to_remove)
mock_catalog <- mock_catalog[-rows_to_remove, ]

cat(sprintf("\nMock catalog created: %d/%d combinations (%.1f%% coverage)\n",
            nrow(mock_catalog),
            nrow(genes) * nrow(cells),
            100 * nrow(mock_catalog) / (nrow(genes) * nrow(cells))))

# Save
output_file <- "data/source/private/eqtl_file_manifest_detailed.csv"
dir.create(dirname(output_file), recursive = TRUE, showWarnings = FALSE)

write.csv(mock_catalog, output_file, row.names = FALSE)
cat(sprintf("Saved to: %s\n", output_file))
cat("\nYou can now run: Rscript jobs/03_curate_target_manifests/generate_manifest.R\n")
