#!/usr/bin/env Rscript
# Install Bioconductor packages for liftOver functionality

cat("Installing Bioconductor packages for genomic coordinate conversion...\n\n")

# Install BiocManager if needed
if (!requireNamespace("BiocManager", quietly = TRUE)) {
  cat("Installing BiocManager...\n")
  install.packages("BiocManager")
}

# Install required Bioconductor packages
bioc_packages <- c("rtracklayer", "GenomicRanges", "IRanges")

cat("Installing Bioconductor packages:\n")
for (pkg in bioc_packages) {
  cat(sprintf("  - %s\n", pkg))
}
cat("\n")

BiocManager::install(bioc_packages, update = FALSE, ask = FALSE)

# Sync with renv
cat("\nSyncing with renv...\n")
renv::snapshot(prompt = FALSE)

cat("\nBioconductor packages installed successfully!\n")
