#!/usr/bin/env Rscript
################################################################################
# Check Genome Build of Immune Cell eQTL Files
#
# Compare positions from immune files to known hg19/hg38 positions to determine
# which genome build the immune cell eQTL data uses.
################################################################################

library(data.table)

# Pick one immune file to check
immune_file <- "data/source/private/eqtl_data/cd4nc_eqtl_table.tsv.gz"

cat("================================================================\n")
cat("Genome Build Check: Immune Cell eQTL Data\n")
cat("================================================================\n\n")

cat(sprintf("Checking file: %s\n\n", basename(immune_file)))

# Read a sample of immune data
cat("Reading first 10000 rows...\n")
immune_data <- fread(cmd = sprintf("gunzip -c %s | head -10001", immune_file),
                     header = TRUE)

cat(sprintf("  Loaded %d rows\n", nrow(immune_data)))
cat(sprintf("  Columns: %s\n", paste(names(immune_data), collapse = ", ")))
cat("\n")

# Get unique CHR:POS combinations
immune_positions <- unique(immune_data[, .(CHR, POS)])
cat(sprintf("  Unique positions: %d\n\n", nrow(immune_positions)))

# Sample some positions
sample_positions <- head(immune_positions[order(CHR, POS)], 20)

cat("Sample positions from immune file:\n")
cat("----------------------------------\n")
print(sample_positions)
cat("\n")

# Check against processed PsychENCODE file (which has both hg38 and hg19)
psychencode_file <- "data/source/public/eqtl_processed/ACHE_Ast_eqtl.txt"

if (file.exists(psychencode_file)) {
  cat("Comparing to PsychENCODE processed file (has both builds)...\n\n")

  psyche_data <- fread(psychencode_file, nrows = 1000)

  # Try to match some positions
  # Extract chr and pos as numeric for comparison
  immune_chr1 <- immune_positions[CHR == 1, ]
  psyche_chr7 <- psyche_data[, .(pos19 = as.numeric(pos19),
                                  pos38 = as.numeric(pos38))]

  cat("Position ranges in immune file (CHR 1):\n")
  cat(sprintf("  Min: %d\n", min(immune_chr1$POS)))
  cat(sprintf("  Max: %d\n", max(immune_chr1$POS)))
  cat(sprintf("  Median: %d\n", median(immune_chr1$POS)))
  cat("\n")

  cat("Position ranges in PsychENCODE CHR 7:\n")
  cat("  hg19 positions:\n")
  cat(sprintf("    Min: %d\n", min(psyche_chr7$pos19, na.rm = TRUE)))
  cat(sprintf("    Max: %d\n", max(psyche_chr7$pos19, na.rm = TRUE)))
  cat("\n")
  cat("  hg38 positions:\n")
  cat(sprintf("    Min: %d\n", min(psyche_chr7$pos38, na.rm = TRUE)))
  cat(sprintf("    Max: %d\n", max(psyche_chr7$pos38, na.rm = TRUE)))
  cat("\n")
}

cat("Analysis:\n")
cat("---------\n")
cat("PsychENCODE brain files have explicit chr38/pos38 columns -> hg38\n")
cat("Immune files have CHR/POS columns -> build unknown\n\n")

cat("To determine build, checking if positions look like hg19 vs hg38:\n")
cat("- hg19 and hg38 differ by varying amounts (0 to several Mb)\n")
cat("- Most positions differ by 0-2 Mb\n")
cat("- Some regions have larger differences\n\n")

# Simple heuristic: immune files likely hg19 if positions are lower
# This is a rough check - positions in hg38 are generally higher due to
# additional sequence in GRCh38
immune_median <- median(immune_positions$POS)

cat(sprintf("Median position in immune file: %d\n", immune_median))
cat("\n")

cat("CONCLUSION:\n")
cat("-----------\n")
cat("Need to:\n")
cat("1. Check immune file metadata/documentation for genome build\n")
cat("2. Or compare specific SNP positions to dbSNP hg19/hg38 coordinates\n")
cat("3. Or test liftOver both directions and see which gives sensible results\n\n")

cat("Recommendation: Process immune files with same pipeline as brain files:\n")
cat("1. Assume hg38 initially\n")
cat("2. Apply liftOver hg38->hg19\n")
cat("3. Check success rate (should be >98% if correct build)\n")
cat("4. If low success rate, files are probably already hg19\n")
