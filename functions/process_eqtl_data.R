#' Process Raw eQTL Data into Gene-Specific Files
#'
#' Extracts gene-specific eQTL summary statistics from raw cell-type-level files
#' and writes individual files for each gene-cell combination with MD5 hashing.
#'
#' @param gene_list Character vector of gene symbols to extract
#' @param cell_types Character vector of cell type abbreviations
#' @param eqtl_source_dir Directory containing raw eQTL .tsv.gz files
#' @param output_dir Directory to write processed gene-specific files
#' @param compute_hashes Logical, whether to compute MD5 hashes (default: TRUE)
#'
#' @return Data frame with columns:
#'   - gene: Gene symbol
#'   - cell_type: Cell type abbreviation
#'   - combination: gene_cell identifier
#'   - local_file_path: Path to processed file
#'   - eqtl_snp_count: Number of SNPs for this gene-cell combination
#'   - md5_hash: MD5 hash of file (if compute_hashes=TRUE)
#'   - file_size_bytes: Size of output file
#'
#' @details
#' Raw eQTL files have naming patterns:
#' - Brain cells: celltype-eqtl-sumstats.{CellType}.tsv.gz (e.g., Ast, Exc, Inh)
#' - Immune cells: {celltype}_eqtl_table.tsv.gz (e.g., cd4nc, bmem, nk)
#'
#' Output files are named: {Gene}_{CellType}_eqtl.txt (tab-delimited)
#'
#' Required columns in raw files:
#' - gene_symbol
#' - snps
#' - chr38, pos38
#' - REF, ALT
#' - beta, se, pvalue
#'
#' COORDINATE SYSTEM HANDLING:
#' Raw eQTL data is in hg38/GRCh38 coordinates (chr38, pos38 columns).
#' UK Biobank genotypes are in hg19/GRCh37.
#' This function performs liftOver during processing, adding chr19/pos19 columns.
#' Both coordinate systems are retained in output files for traceability.
#'
#' @examples
#' # Process subset of genes
#' genes <- c("APOE", "SNCA", "LRRK2")
#' cells <- c("Ast", "Mic", "cd4nc")
#'
#' manifest <- process_eqtl_data(
#'   gene_list = genes,
#'   cell_types = cells,
#'   eqtl_source_dir = "data/source/private/eqtl_data",
#'   output_dir = "data/in_progress/private/eqtl_processed"
#' )
#'
#' @export
process_eqtl_data <- function(gene_list,
                              cell_types,
                              eqtl_source_dir,
                              output_dir,
                              compute_hashes = TRUE,
                              n_cores = parallel::detectCores() - 1) {

  # Validate inputs
  if (!dir.exists(eqtl_source_dir)) {
    stop(sprintf("eQTL source directory not found: %s", eqtl_source_dir))
  }

  # Create output directory
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
    message(sprintf("Created output directory: %s", output_dir))
  }

  # Map cell types to file names
  cell_file_map <- get_eqtl_file_mapping(eqtl_source_dir)

  # Check which cell types are available
  available_cells <- intersect(cell_types, names(cell_file_map))
  missing_cells <- setdiff(cell_types, names(cell_file_map))

  if (length(missing_cells) > 0) {
    warning(sprintf("No eQTL files found for cell types: %s",
                    paste(missing_cells, collapse = ", ")))
  }

  if (length(available_cells) == 0) {
    stop("No eQTL files found for any requested cell types")
  }

  message(sprintf("Processing %d genes × %d cell types...",
                  length(gene_list), length(available_cells)))
  message(sprintf("Using %d cores for parallel processing", n_cores))

  # Define worker function for processing one cell type
  process_cell_type <- function(cell_type) {
    cell_results <- data.frame(
      gene = character(),
      cell_type = character(),
      combination = character(),
      local_file_path = character(),
      eqtl_snp_count = integer(),
      md5_hash = character(),
      file_size_bytes = numeric(),
      stringsAsFactors = FALSE
    )

    eqtl_file <- cell_file_map[[cell_type]]
    message(sprintf("\nProcessing cell type: %s", cell_type))
    message(sprintf("  Reading: %s", basename(eqtl_file)))

    # Read raw eQTL data for this cell type
    tryCatch({
      eqtl_data <- read_eqtl_file(eqtl_file)
      message(sprintf("  Loaded %d total eQTL records", nrow(eqtl_data)))

      # Extract data for each gene
      for (gene in gene_list) {
        # Filter to this gene
        gene_data <- eqtl_data[eqtl_data$gene_symbol == gene, ]

        if (nrow(gene_data) == 0) {
          # No eQTL data for this gene-cell combination
          next
        }

        # Perform liftOver to add hg19 coordinates
        tryCatch({
          gene_data <- liftover_coordinates(gene_data)
        }, error = function(e) {
          warning(sprintf("LiftOver failed for %s_%s: %s", gene, cell_type, e$message))
          # Continue with hg38 coordinates only (chr19/pos19 will be NA)
        })

        # Create output file name
        out_file <- file.path(output_dir, sprintf("%s_%s_eqtl.txt", gene, cell_type))

        # Write gene-specific file
        write.table(gene_data, out_file, sep = "\t", row.names = FALSE,
                    quote = FALSE, col.names = TRUE)

        # Compute hash if requested
        file_hash <- if (compute_hashes) {
          tools::md5sum(out_file)[[1]]
        } else {
          NA_character_
        }

        # Record result
        cell_results <- rbind(cell_results, data.frame(
          gene = gene,
          cell_type = cell_type,
          combination = paste(gene, cell_type, sep = "_"),
          local_file_path = out_file,
          eqtl_snp_count = nrow(gene_data),
          md5_hash = file_hash,
          file_size_bytes = file.size(out_file),
          stringsAsFactors = FALSE
        ))
      }

    }, error = function(e) {
      warning(sprintf("Error processing cell type %s: %s", cell_type, e$message))
    })

    return(cell_results)
  }

  # Process cell types in parallel
  if (.Platform$OS.type == "unix") {
    # Use mclapply on Unix/Mac
    results_list <- parallel::mclapply(
      available_cells,
      process_cell_type,
      mc.cores = n_cores
    )
  } else {
    # Use parLapply on Windows
    cl <- parallel::makeCluster(n_cores)
    parallel::clusterExport(cl, c("gene_list", "cell_file_map", "output_dir",
                                    "compute_hashes", "read_eqtl_file",
                                    "liftover_coordinates"),
                             envir = environment())
    results_list <- parallel::parLapply(cl, available_cells, process_cell_type)
    parallel::stopCluster(cl)
  }

  # Combine results from all cell types
  results <- do.call(rbind, results_list)

  message(sprintf("\nProcessing complete: %d gene-cell combinations written", nrow(results)))

  return(results)
}


#' Get eQTL File Mapping
#'
#' Maps cell type abbreviations to raw eQTL file paths.
#'
#' @param eqtl_source_dir Directory containing raw eQTL files
#'
#' @return Named list mapping cell type to file path
#'
#' @keywords internal
get_eqtl_file_mapping <- function(eqtl_source_dir) {

  # List all .tsv.gz files in source directory
  all_files <- list.files(eqtl_source_dir, pattern = "\\.tsv\\.gz$", full.names = TRUE)

  if (length(all_files) == 0) {
    stop(sprintf("No .tsv.gz files found in %s", eqtl_source_dir))
  }

  # Create mapping
  file_map <- list()

  for (file_path in all_files) {
    file_name <- basename(file_path)

    # Skip corrupted or questionable files
    if (grepl("corrupted|IN_QUESTION", file_name, ignore.case = TRUE)) {
      next
    }

    # Brain cell types: celltype-eqtl-sumstats.{CellType}.tsv.gz
    if (grepl("^celltype-eqtl-sumstats\\.", file_name)) {
      # Extract cell type (between last . and .tsv.gz)
      cell_type <- sub(".*\\.([^.]+)\\.tsv\\.gz$", "\\1", file_name)
      file_map[[cell_type]] <- file_path
    }
    # Immune cell types: {celltype}_eqtl_table.tsv.gz
    else if (grepl("_eqtl_table\\.tsv\\.gz$", file_name)) {
      # Extract cell type (everything before _eqtl_table)
      cell_type <- sub("_eqtl_table\\.tsv\\.gz$", "", file_name)
      file_map[[cell_type]] <- file_path
    }
  }

  if (length(file_map) == 0) {
    stop("No valid eQTL files found after filtering")
  }

  message(sprintf("Mapped %d cell types to eQTL files", length(file_map)))

  return(file_map)
}


#' Read eQTL File
#'
#' Reads compressed eQTL file and standardizes column names.
#'
#' @param file_path Path to .tsv.gz file
#'
#' @return Data frame with standardized columns
#'
#' @keywords internal
read_eqtl_file <- function(file_path) {

  # Read compressed TSV using data.table for speed (5-10x faster than read.table)
  eqtl_data <- data.table::fread(file_path, header = TRUE, sep = "\t",
                                  stringsAsFactors = FALSE, data.table = FALSE,
                                  showProgress = FALSE)

  # Verify required columns
  required_cols <- c("gene_symbol", "snps", "chr38", "pos38",
                     "REF", "ALT", "beta", "se", "pvalue")

  missing_cols <- setdiff(required_cols, names(eqtl_data))
  if (length(missing_cols) > 0) {
    stop(sprintf("Missing required columns in %s: %s",
                 basename(file_path), paste(missing_cols, collapse = ", ")))
  }

  # Standardize column names for output
  # Keep original hg38 coordinate columns but add standardized names
  eqtl_data$CHR <- eqtl_data$chr38
  eqtl_data$BP <- eqtl_data$pos38
  eqtl_data$SNP <- eqtl_data$snps
  eqtl_data$A1 <- eqtl_data$ALT  # Effect allele
  eqtl_data$A2 <- eqtl_data$REF  # Reference allele
  eqtl_data$BETA <- eqtl_data$beta
  eqtl_data$SE <- eqtl_data$se
  eqtl_data$P <- eqtl_data$pvalue

  # Select and order columns for output
  # Include original column names for documentation
  output_cols <- c("SNP", "CHR", "BP", "A1", "A2", "BETA", "SE", "P",
                   "gene_symbol", "chr38", "pos38", "REF", "ALT")

  # Only keep columns that exist
  existing_cols <- intersect(output_cols, names(eqtl_data))

  return(eqtl_data[, existing_cols])
}


#' Validate eQTL Processing Results
#'
#' Performs QC checks on processed eQTL files.
#'
#' @param results Data frame returned by process_eqtl_data()
#'
#' @return List with validation results
#'
#' @examples
#' validation <- validate_eqtl_processing(results)
#' print(validation$summary)
#'
#' @export
validate_eqtl_processing <- function(results) {

  validation <- list()

  # Overall counts
  validation$summary <- data.frame(
    metric = c("Total combinations processed",
               "Total SNPs",
               "Mean SNPs per combination",
               "Median SNPs per combination",
               "Min SNPs",
               "Max SNPs"),
    value = c(nrow(results),
              sum(results$eqtl_snp_count),
              round(mean(results$eqtl_snp_count), 1),
              median(results$eqtl_snp_count),
              min(results$eqtl_snp_count),
              max(results$eqtl_snp_count)),
    stringsAsFactors = FALSE
  )

  # By gene
  gene_summary <- aggregate(
    cbind(combinations = cell_type, total_snps = eqtl_snp_count) ~ gene,
    data = results,
    FUN = function(x) if (is.numeric(x)) sum(x) else length(unique(x))
  )
  gene_summary <- gene_summary[order(-gene_summary$total_snps), ]
  validation$by_gene <- gene_summary

  # By cell type
  cell_summary <- aggregate(
    cbind(genes = gene, total_snps = eqtl_snp_count) ~ cell_type,
    data = results,
    FUN = function(x) if (is.numeric(x)) sum(x) else length(unique(x))
  )
  cell_summary <- cell_summary[order(-cell_summary$total_snps), ]
  validation$by_cell_type <- cell_summary

  # Check for duplicates
  dup_combos <- results$combination[duplicated(results$combination)]
  if (length(dup_combos) > 0) {
    validation$duplicates <- dup_combos
    warning(sprintf("Found %d duplicate combinations", length(dup_combos)))
  } else {
    validation$duplicates <- character(0)
  }

  # Check for files with very few SNPs
  low_snp_threshold <- 10
  low_snp <- results[results$eqtl_snp_count < low_snp_threshold, ]
  if (nrow(low_snp) > 0) {
    validation$low_snp_count <- low_snp
    warning(sprintf("Found %d combinations with < %d SNPs",
                    nrow(low_snp), low_snp_threshold))
  } else {
    validation$low_snp_count <- data.frame()
  }

  return(validation)
}
