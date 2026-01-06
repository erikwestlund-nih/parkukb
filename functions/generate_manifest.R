#' Generate Gene-Cell Target Manifest
#'
#' Creates master manifest combining gene coordinates, cell types, and eQTL file locations
#' with calculated genomic windows and full provenance metadata.
#'
#' @param gene_coords Data frame with gene coordinates (from get_gene_coordinates())
#' @param cell_types Data frame with cell type definitions
#' @param eqtl_files Data frame with eQTL file locations and IDs (from DNAnexus catalog)
#' @param window_kb Integer, window size in kilobases (default: 100)
#' @param genome_build Character, genome build (default: "hg19")
#' @param data_source Character, eQTL data source name
#' @param version Character, manifest version (default: "1.0")
#'
#' @return Data frame with complete gene-cell manifest
#'
#' @details
#' This function addresses multiple v1 bugs by:
#' 1. Normalizing chromosome labels consistently
#' 2. Clamping genomic windows to chromosome boundaries
#' 3. Documenting coordinate system explicitly
#' 4. Adding full provenance metadata
#'
#' Output schema matches implementation-plan.md specification:
#' - gene, cell_type, combination (identifiers)
#' - chromosome (normalized: 1-22, X, Y, MT)
#' - gene_start, gene_end (hg19 coordinates)
#' - window_start, window_end (clamped to [1, chr_length])
#' - eqtl_file_id (DNAnexus file ID)
#' - eqtl_snp_count, genome_build, data_source
#' - created_date, version
#'
#' @examples
#' # Load required data
#' genes <- read.csv("data/source/public/druggable_genome_coordinates_hg19.csv")
#' cells <- read.csv("data/source/public/cell_types.csv")
#' eqtl <- read.csv("data/source/private/eqtl_file_manifest_detailed.csv")
#'
#' # Generate manifest
#' manifest <- generate_manifest(
#'   gene_coords = genes,
#'   cell_types = cells,
#'   eqtl_files = eqtl,
#'   window_kb = 100,
#'   genome_build = "hg19",
#'   data_source = "PsychENCODE",
#'   version = "1.0"
#' )
#'
#' @export
generate_manifest <- function(gene_coords,
                              cell_types,
                              eqtl_files,
                              window_kb = 100,
                              genome_build = "hg19",
                              data_source = "Unknown",
                              version = "1.0") {

  # Validate inputs
  required_gene_cols <- c("gene", "chromosome", "gene_start", "gene_end")
  missing_gene <- setdiff(required_gene_cols, names(gene_coords))
  if (length(missing_gene) > 0) {
    stop(sprintf("Missing required gene_coords columns: %s", paste(missing_gene, collapse = ", ")))
  }

  required_cell_cols <- c("cell_type")
  missing_cell <- setdiff(required_cell_cols, names(cell_types))
  if (length(missing_cell) > 0) {
    stop(sprintf("Missing required cell_types columns: %s", paste(missing_cell, collapse = ", ")))
  }

  required_eqtl_cols <- c("gene", "cell_type", "file_id")
  missing_eqtl <- setdiff(required_eqtl_cols, names(eqtl_files))
  if (length(missing_eqtl) > 0) {
    stop(sprintf("Missing required eqtl_files columns: %s", paste(missing_eqtl, collapse = ", ")))
  }

  message(sprintf("Generating manifest with %d genes × %d cell types...",
                  nrow(gene_coords), nrow(cell_types)))

  # Create all gene-cell combinations
  manifest <- expand.grid(
    gene = gene_coords$gene,
    cell_type = cell_types$cell_type,
    stringsAsFactors = FALSE
  )

  message(sprintf("Created %d potential gene-cell combinations", nrow(manifest)))

  # Add gene coordinates
  manifest <- merge(
    manifest,
    gene_coords[, c("gene", "chromosome", "gene_start", "gene_end", "ensembl_gene_id")],
    by = "gene",
    all.x = TRUE
  )

  # Add cell type category
  if ("category" %in% names(cell_types)) {
    manifest <- merge(
      manifest,
      cell_types[, c("cell_type", "category")],
      by = "cell_type",
      all.x = TRUE
    )
  }

  # Create combination identifier
  manifest$combination <- paste(manifest$gene, manifest$cell_type, sep = "_")

  # Add eQTL file information
  # Match on gene and cell_type
  eqtl_match <- eqtl_files[, c("gene", "cell_type", "file_id")]
  names(eqtl_match)[names(eqtl_match) == "file_id"] <- "eqtl_file_id"

  manifest <- merge(
    manifest,
    eqtl_match,
    by = c("gene", "cell_type"),
    all.x = TRUE
  )

  # Count how many have eQTL files
  n_with_eqtl <- sum(!is.na(manifest$eqtl_file_id))
  message(sprintf("Matched %d/%d combinations with eQTL files (%.1f%%)",
                  n_with_eqtl, nrow(manifest), 100 * n_with_eqtl / nrow(manifest)))

  # Calculate genomic windows using clamp_genomic_window()
  message("Calculating genomic windows...")

  windows <- clamp_genomic_window(
    chr = manifest$chromosome,
    gene_start = manifest$gene_start,
    gene_end = manifest$gene_end,
    window_kb = window_kb,
    genome_build = genome_build
  )

  # Add window coordinates
  manifest$window_start <- windows$window_start
  manifest$window_end <- windows$window_end
  manifest$window_clamped <- windows$clamped

  # Count clamped windows
  n_clamped <- sum(manifest$window_clamped, na.rm = TRUE)
  if (n_clamped > 0) {
    message(sprintf("Note: %d windows clamped to chromosome boundaries", n_clamped))
  }

  # Add eQTL SNP count if available in input data
  if ("eqtl_snp_count" %in% names(eqtl_files)) {
    eqtl_snp_match <- eqtl_files[, c("gene", "cell_type", "eqtl_snp_count")]
    manifest <- merge(
      manifest,
      eqtl_snp_match,
      by = c("gene", "cell_type"),
      all.x = TRUE
    )
  }
  # Note: If eqtl_snp_count not available, column is omitted (not created with NA)

  # Add metadata
  manifest$genome_build <- genome_build
  manifest$data_source <- data_source
  manifest$created_date <- as.character(Sys.Date())
  manifest$version <- version
  manifest$window_kb <- window_kb

  # Reorder columns to match schema
  col_order <- c(
    # Identifiers
    "gene", "cell_type", "combination",

    # Genomic coordinates
    "chromosome", "gene_start", "gene_end",
    "window_start", "window_end", "window_clamped",

    # eQTL information
    "eqtl_file_id", "eqtl_snp_count",

    # Metadata
    "genome_build", "data_source", "window_kb",
    "created_date", "version",

    # Optional columns
    "ensembl_gene_id", "category"
  )

  # Only keep columns that exist
  existing_cols <- intersect(col_order, names(manifest))
  manifest <- manifest[, existing_cols]

  # Sort by gene, then cell type
  manifest <- manifest[order(manifest$gene, manifest$cell_type), ]
  rownames(manifest) <- NULL

  message(sprintf("Manifest complete: %d total combinations, %d with eQTL data",
                  nrow(manifest), n_with_eqtl))

  return(manifest)
}


#' Validate Manifest Against v1 Combinations
#'
#' Compares generated manifest against v1 gene-cell combinations to identify
#' new, missing, or changed combinations.
#'
#' @param manifest Data frame, generated manifest
#' @param v1_combinations Data frame or file path to v1 gene-cell combinations
#'
#' @return List with validation results
#'
#' @details
#' Checks:
#' - Combinations present in v2 but not v1 (new)
#' - Combinations present in v1 but not v2 (missing)
#' - Combinations in both (matched)
#'
#' @examples
#' validation <- validate_manifest_vs_v1(
#'   manifest = manifest,
#'   v1_combinations = "/Users/erikwestlund/code/parkukb/scripts/gers/gene_cell_combinations.csv"
#' )
#'
#' @export
validate_manifest_vs_v1 <- function(manifest, v1_combinations) {

  # Load v1 combinations if file path provided
  if (is.character(v1_combinations)) {
    if (!file.exists(v1_combinations)) {
      stop(sprintf("v1 combinations file not found: %s", v1_combinations))
    }
    v1_data <- read.csv(v1_combinations, stringsAsFactors = FALSE)
  } else {
    v1_data <- v1_combinations
  }

  # Create combination identifiers
  v1_combos <- paste(v1_data$gene, v1_data$cell_type, sep = "_")
  v2_combos <- manifest$combination

  # Compare
  in_both <- intersect(v2_combos, v1_combos)
  only_v1 <- setdiff(v1_combos, v2_combos)
  only_v2 <- setdiff(v2_combos, v1_combos)

  # Calculate match rate (guard against divide-by-zero)
  if (length(v1_combos) == 0) {
    match_rate <- NA_real_
    warning("v1 combinations is empty, cannot calculate match rate")
  } else {
    match_rate <- length(in_both) / length(v1_combos)
  }

  # Create validation report
  validation <- list(
    summary = data.frame(
      metric = c("v1 combinations", "v2 combinations", "Matched", "Only in v1", "Only in v2"),
      count = c(length(v1_combos), length(v2_combos), length(in_both),
                length(only_v1), length(only_v2)),
      stringsAsFactors = FALSE
    ),
    matched = in_both,
    only_v1 = only_v1,
    only_v2 = only_v2,
    match_rate = match_rate
  )

  # Print summary
  message("\nManifest Validation vs v1:")
  message("===========================")
  message(sprintf("v1 combinations: %d", length(v1_combos)))
  message(sprintf("v2 combinations: %d", length(v2_combos)))
  message(sprintf("Matched: %d (%.1f%%)", length(in_both), 100 * validation$match_rate))

  if (length(only_v1) > 0) {
    message(sprintf("\nOnly in v1 (%d):", length(only_v1)))
    message(paste("  ", head(only_v1, 10), collapse = "\n"))
    if (length(only_v1) > 10) {
      message(sprintf("  ... and %d more", length(only_v1) - 10))
    }
  }

  if (length(only_v2) > 0) {
    message(sprintf("\nOnly in v2 (%d):", length(only_v2)))
    message(paste("  ", head(only_v2, 10), collapse = "\n"))
    if (length(only_v2) > 10) {
      message(sprintf("  ... and %d more", length(only_v2) - 10))
    }
  }

  return(validation)
}


#' Create Manifest Summary Statistics
#'
#' Generates summary statistics for QC and validation
#'
#' @param manifest Data frame, generated manifest
#'
#' @return List with summary statistics
#'
#' @examples
#' summary <- manifest_summary(manifest)
#' print(summary$by_chromosome)
#'
#' @export
manifest_summary <- function(manifest) {

  summary_list <- list()

  # Overall counts
  summary_list$overall <- data.frame(
    total_combinations = nrow(manifest),
    with_eqtl = sum(!is.na(manifest$eqtl_file_id)),
    without_eqtl = sum(is.na(manifest$eqtl_file_id)),
    eqtl_coverage_pct = 100 * sum(!is.na(manifest$eqtl_file_id)) / nrow(manifest),
    stringsAsFactors = FALSE
  )

  # By chromosome
  if ("chromosome" %in% names(manifest)) {
    chr_summary <- aggregate(
      cbind(total = gene) ~ chromosome,
      data = manifest[!duplicated(manifest$gene), ],
      FUN = length
    )
    chr_summary <- chr_summary[order(-chr_summary$total), ]
    summary_list$by_chromosome <- chr_summary
  }

  # By cell type
  if ("cell_type" %in% names(manifest)) {
    cell_summary <- aggregate(
      cbind(total = gene, with_eqtl = !is.na(eqtl_file_id)) ~ cell_type,
      data = manifest,
      FUN = function(x) if (is.logical(x)) sum(x) else length(unique(x))
    )
    cell_summary$coverage_pct <- 100 * cell_summary$with_eqtl / cell_summary$total
    cell_summary <- cell_summary[order(-cell_summary$total), ]
    summary_list$by_cell_type <- cell_summary
  }

  # By category (brain vs immune)
  if ("category" %in% names(manifest)) {
    cat_summary <- aggregate(
      cbind(total = combination, with_eqtl = !is.na(eqtl_file_id)) ~ category,
      data = manifest,
      FUN = function(x) if (is.logical(x)) sum(x) else length(x)
    )
    cat_summary$coverage_pct <- 100 * cat_summary$with_eqtl / cat_summary$total
    summary_list$by_category <- cat_summary
  }

  # Window clamping
  if ("window_clamped" %in% names(manifest)) {
    summary_list$window_clamping <- data.frame(
      total_windows = nrow(manifest),
      clamped = sum(manifest$window_clamped, na.rm = TRUE),
      not_clamped = sum(!manifest$window_clamped, na.rm = TRUE),
      clamping_rate_pct = 100 * sum(manifest$window_clamped, na.rm = TRUE) / nrow(manifest),
      stringsAsFactors = FALSE
    )
  }

  return(summary_list)
}
