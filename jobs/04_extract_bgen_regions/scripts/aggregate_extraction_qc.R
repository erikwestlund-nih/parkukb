#!/usr/bin/env Rscript

# Aggregate extraction QC files and generate summaries
# Job 04: Extract BGEN Regions
#
# This script downloads QC files from DNAnexus, aggregates them,
# and generates extraction_summary.txt and failed_extractions.txt
#
# Usage:
#   Rscript aggregate_extraction_qc.R --chromosome 19
#   Rscript aggregate_extraction_qc.R --chromosome all

library(optparse)

option_list <- list(
  make_option(c("-c", "--chromosome"), type = "character", default = "19",
              help = "Chromosome to process (1-22, X, Y, or 'all') [default: %default]"),
  make_option(c("-d", "--destination"), type = "character",
              default = "/outputs/extracted_genotypes",
              help = "DNAnexus destination path [default: %default]"),
  make_option(c("-o", "--output-dir"), type = "character",
              default = "data/in_progress/private/extraction_qc",
              help = "Local output directory for QC summaries [default: %default]")
)

opt <- parse_args(OptionParser(option_list = option_list))

# Ensure output directory exists
dir.create(opt$output_dir, recursive = TRUE, showWarnings = FALSE)

# Get chromosomes to process
if (opt$chromosome == "all") {
  chromosomes <- c(1:22, "X", "Y")
} else {
  chromosomes <- opt$chromosome
}

message("Processing QC files for ", length(chromosomes), " chromosome(s)")

# Process each chromosome
for (chr in chromosomes) {
  message("\nProcessing chromosome ", chr, "...")

  chr_path <- sprintf("%s/chr%s", opt$destination, chr)

  # List QC files on platform (in qc/ subdirectory with correct suffix)
  message("  Listing QC files on DNAnexus...")
  qc_path <- sprintf("%s/qc", chr_path)
  qc_files_cmd <- sprintf("dx find data --path '%s' --name '*_extraction_qc.txt' --brief", qc_path)
  qc_file_ids <- system(qc_files_cmd, intern = TRUE)

  if (length(qc_file_ids) == 0) {
    message("  No QC files found for chromosome ", chr)
    next
  }

  message("  Found ", length(qc_file_ids), " QC files")

  # Download QC files
  qc_dir <- file.path(opt$output_dir, sprintf("chr%s", chr))
  dir.create(qc_dir, recursive = TRUE, showWarnings = FALSE)

  qc_data <- list()
  failed_extractions <- list()

  for (file_id in qc_file_ids) {
    # Download QC file
    temp_file <- tempfile(fileext = ".txt")
    download_cmd <- sprintf("dx download %s -o %s", file_id, temp_file)
    system(download_cmd, ignore.stdout = TRUE, ignore.stderr = TRUE)

    if (file.exists(temp_file)) {
      # Parse QC file
      qc_lines <- readLines(temp_file)
      qc_record <- list()

      for (line in qc_lines) {
        parts <- strsplit(line, ": ", fixed = TRUE)[[1]]
        if (length(parts) == 2) {
          key <- gsub(" ", "_", parts[1])
          value <- parts[2]
          qc_record[[key]] <- value
        }
      }

      # Store record
      if (qc_record$Extraction_Status == "SUCCESS") {
        qc_data[[length(qc_data) + 1]] <- qc_record
      } else {
        failed_extractions[[length(failed_extractions) + 1]] <- qc_record
      }

      unlink(temp_file)
    }
  }

  # Generate extraction summary
  summary_file <- file.path(qc_dir, "extraction_summary.txt")

  cat("", file = summary_file)
  cat("================================================================\n", file = summary_file, append = TRUE)
  cat(sprintf("Chromosome %s Extraction Summary\n", chr), file = summary_file, append = TRUE)
  cat("================================================================\n", file = summary_file, append = TRUE)
  cat("\n", file = summary_file, append = TRUE)
  cat(sprintf("Generated: %s\n", Sys.time()), file = summary_file, append = TRUE)
  cat(sprintf("Chromosome: %s\n", chr), file = summary_file, append = TRUE)
  cat("\n", file = summary_file, append = TRUE)

  cat("Extraction Results:\n\n", file = summary_file, append = TRUE)
  cat(sprintf("  Total combinations attempted: %d\n", length(qc_data) + length(failed_extractions)),
      file = summary_file, append = TRUE)
  cat(sprintf("  Successful extractions: %d\n", length(qc_data)),
      file = summary_file, append = TRUE)
  cat(sprintf("  Failed extractions: %d\n", length(failed_extractions)),
      file = summary_file, append = TRUE)
  cat("\n", file = summary_file, append = TRUE)

  if (length(qc_data) > 0) {
    cat("Successful Extractions:\n\n", file = summary_file, append = TRUE)

    for (record in qc_data) {
      cat(sprintf("  %s_%s:\n", record$Gene, record$Cell_Type),
          file = summary_file, append = TRUE)
      cat(sprintf("    Window: %s\n", record$Genomic_Window),
          file = summary_file, append = TRUE)
      cat(sprintf("    File: %s\n", record$BGEN_File),
          file = summary_file, append = TRUE)
      cat(sprintf("    Size: %s bytes (%.2f MB)\n",
                  record$File_Size_Bytes,
                  as.numeric(record$File_Size_Bytes) / 1024^2),
          file = summary_file, append = TRUE)
      cat("\n", file = summary_file, append = TRUE)
    }

    # Calculate total size
    total_size <- sum(sapply(qc_data, function(x) as.numeric(x$File_Size_Bytes)))
    cat(sprintf("Total extracted data size: %.2f MB (%.2f GB)\n",
                total_size / 1024^2, total_size / 1024^3),
        file = summary_file, append = TRUE)
  }

  cat("\n", file = summary_file, append = TRUE)
  cat("================================================================\n", file = summary_file, append = TRUE)

  message("  Summary saved locally to: ", summary_file)

  # Upload summary to platform
  message("  Uploading summary to DNAnexus...")
  upload_cmd <- sprintf("dx upload %s --path '%s/extraction_summary.txt' --brief",
                        summary_file, chr_path)
  upload_result <- system(upload_cmd, intern = TRUE, ignore.stderr = FALSE)

  if (length(upload_result) > 0) {
    message("  Summary uploaded to platform: ", chr_path, "/extraction_summary.txt")
  } else {
    warning("  Failed to upload summary to platform")
  }

  # Generate failed extractions file if any failures
  if (length(failed_extractions) > 0) {
    failed_file <- file.path(qc_dir, "failed_extractions.txt")

    cat("", file = failed_file)
    cat("================================================================\n", file = failed_file, append = TRUE)
    cat(sprintf("Failed Extractions - Chromosome %s\n", chr), file = failed_file, append = TRUE)
    cat("================================================================\n", file = failed_file, append = TRUE)
    cat("\n", file = failed_file, append = TRUE)

    for (record in failed_extractions) {
      cat(sprintf("%s_%s:\n", record$Gene, record$Cell_Type),
          file = failed_file, append = TRUE)
      cat(sprintf("  Chromosome: %s\n", record$Chromosome),
          file = failed_file, append = TRUE)
      cat(sprintf("  Window: %s\n", record$Genomic_Window),
          file = failed_file, append = TRUE)
      cat(sprintf("  Error: %s\n", record$Error),
          file = failed_file, append = TRUE)
      cat(sprintf("  Timestamp: %s\n", record$Timestamp),
          file = failed_file, append = TRUE)
      cat("\n", file = failed_file, append = TRUE)
    }

    message("  Failed extractions saved locally to: ", failed_file)

    # Upload failed extractions to platform
    message("  Uploading failed extractions to DNAnexus...")
    upload_cmd <- sprintf("dx upload %s --path '%s/failed_extractions.txt' --brief",
                          failed_file, chr_path)
    upload_result <- system(upload_cmd, intern = TRUE, ignore.stderr = FALSE)

    if (length(upload_result) > 0) {
      message("  Failed extractions uploaded to platform: ", chr_path, "/failed_extractions.txt")
    } else {
      warning("  Failed to upload failed extractions to platform")
    }
  }
}

message("\nQC aggregation complete!")
message("Output directory: ", opt$output_dir)
