#' Select Primary Effect-Size Column from eQTL Data
#'
#' Identifies and selects the primary effect-size column from eQTL summary
#' statistics, resolving ambiguity when multiple effect columns exist.
#'
#' @param eqtl_data Data frame containing eQTL summary statistics
#' @param preference_order Character vector of column name patterns in priority order
#' @param verbose Logical, print selection message (default: TRUE)
#'
#' @return Character string, name of selected effect-size column
#'
#' @details
#' This function addresses the critical v1 bug where multiple effect-size columns
#' existed in source eQTL tables, leading downstream jobs to select incorrect fields.
#'
#' Default preference order:
#' 1. "beta" - Direct effect size
#' 2. "slope" - Linear regression coefficient
#' 3. "effect" - Generic effect measure
#' 4. "log_or" - Log odds ratio
#'
#' Column matching is case-insensitive and uses prefix matching.
#'
#' @examples
#' # eQTL data with multiple effect columns
#' eqtl <- data.frame(
#'   snp = "rs123",
#'   beta_nominal = 0.5,
#'   beta_adjusted = 0.48,
#'   slope = 0.52
#' )
#' select_effect_column(eqtl)  # Returns "beta_nominal" (first "beta" match)
#'
#' @export
select_effect_column <- function(eqtl_data,
                                 preference_order = c("beta", "slope", "effect", "log_or"),
                                 verbose = TRUE) {
  available_cols <- names(eqtl_data)
  available_cols_lower <- tolower(available_cols)

  for (pattern in preference_order) {
    # Find columns starting with this pattern (case insensitive)
    pattern_lower <- tolower(pattern)
    matches_idx <- grepl(paste0("^", pattern_lower), available_cols_lower)

    if (any(matches_idx)) {
      selected <- available_cols[matches_idx][1]  # Take first match

      if (verbose) {
        message(sprintf("Selected effect column: '%s' (pattern: '%s')", selected, pattern))

        # Warn if multiple matches
        n_matches <- sum(matches_idx)
        if (n_matches > 1) {
          all_matches <- available_cols[matches_idx]
          message(sprintf(
            "  Note: %d columns matched '%s': %s",
            n_matches, pattern, paste(all_matches, collapse = ", ")
          ))
        }
      }

      return(selected)
    }
  }

  # No matches found
  stop(sprintf(
    "No valid effect-size column found in eQTL data.\nSearched for: %s\nAvailable columns: %s",
    paste(preference_order, collapse = ", "),
    paste(available_cols, collapse = ", ")
  ))
}


#' Harmonize eQTL Data Schema
#'
#' Standardizes eQTL summary statistics to consistent column names and formats
#'
#' @param eqtl_data Data frame, raw eQTL data
#' @param effect_col Character, name of effect-size column (auto-detected if NULL)
#' @param standardize_chr Logical, normalize chromosome labels (default: TRUE)
#' @param genome_build Character, genome build (default: "hg19")
#'
#' @return Data frame with standardized schema
#'
#' @details
#' Output schema:
#' - snp_id: SNP identifier (rsID or chr:pos)
#' - chromosome: Normalized (1-22, X, Y, MT)
#' - position: Genomic position (integer)
#' - ref_allele: Reference allele
#' - alt_allele: Alternate/effect allele
#' - effect_size: Primary effect estimate
#' - std_error: Standard error
#' - p_value: P-value
#' - n_samples: Sample size (if available)
#'
#' @examples
#' raw_eqtl <- data.frame(
#'   variant_id = "rs123",
#'   chr = "chr19",
#'   pos = 123456,
#'   ref = "A",
#'   alt = "G",
#'   beta = 0.5,
#'   se = 0.1,
#'   pval = 1e-5
#' )
#' harmonize_eqtl_data(raw_eqtl)
#'
#' @export
harmonize_eqtl_data <- function(eqtl_data,
                                effect_col = NULL,
                                standardize_chr = TRUE,
                                genome_build = "hg19",
                                verbose = TRUE) {
  # Auto-detect effect column if not provided
  if (is.null(effect_col)) {
    effect_col <- select_effect_column(eqtl_data, verbose = TRUE)
  }

  # Common column name mappings (case-insensitive)
  col_map <- list(
    snp_id = c("snp", "variant_id", "rsid", "snp_id", "id", "marker"),
    chromosome = c("chr", "chromosome", "chrom", "chr_name"),
    position = c("pos", "position", "bp", "base_pair_location"),
    ref_allele = c("ref", "ref_allele", "a1", "allele1", "reference"),
    alt_allele = c("alt", "alt_allele", "a2", "allele2", "effect_allele"),
    std_error = c("se", "std_error", "stderr", "standard_error"),
    p_value = c("pval", "p_value", "pvalue", "p"),
    n_samples = c("n", "n_samples", "sample_size", "n_eff")
  )

  # Find matching columns
  find_column <- function(patterns, data_cols) {
    data_cols_lower <- tolower(data_cols)
    for (pattern in patterns) {
      matches <- which(data_cols_lower == tolower(pattern))
      if (length(matches) > 0) {
        return(names(data_cols)[matches[1]])
      }
    }
    return(NA_character_)
  }

  data_cols <- names(eqtl_data)

  # Build column mapping
  mapped_cols <- list(
    snp_id = find_column(col_map$snp_id, data_cols),
    chromosome = find_column(col_map$chromosome, data_cols),
    position = find_column(col_map$position, data_cols),
    ref_allele = find_column(col_map$ref_allele, data_cols),
    alt_allele = find_column(col_map$alt_allele, data_cols),
    effect_size = effect_col,
    std_error = find_column(col_map$std_error, data_cols),
    p_value = find_column(col_map$p_value, data_cols),
    n_samples = find_column(col_map$n_samples, data_cols)
  )

  # Check required columns
  required <- c("snp_id", "chromosome", "position", "effect_size", "p_value")
  required_vals <- unlist(mapped_cols[required])
  missing <- required[is.na(required_vals)]

  if (length(missing) > 0) {
    stop(sprintf(
      "Missing required columns: %s\nAvailable: %s",
      paste(missing, collapse = ", "),
      paste(data_cols, collapse = ", ")
    ))
  }

  # Helper to safely get column
  get_col <- function(col_name, as_type = NULL) {
    if (is.null(col_name) || length(col_name) == 0 || is.na(col_name)) {
      n_rows <- nrow(eqtl_data)
      if (is.null(as_type)) return(rep(NA_character_, n_rows))
      if (as_type == "integer") return(rep(NA_integer_, n_rows))
      if (as_type == "numeric") return(rep(NA_real_, n_rows))
      return(rep(NA_character_, n_rows))
    }
    col_data <- eqtl_data[[col_name]]
    if (!is.null(as_type)) {
      if (as_type == "integer") col_data <- as.integer(col_data)
      if (as_type == "numeric") col_data <- as.numeric(col_data)
    }
    return(col_data)
  }

  # Select and rename columns
  harmonized <- data.frame(
    snp_id = get_col(mapped_cols$snp_id),
    chromosome = get_col(mapped_cols$chromosome),
    position = get_col(mapped_cols$position, "integer"),
    ref_allele = get_col(mapped_cols$ref_allele),
    alt_allele = get_col(mapped_cols$alt_allele),
    effect_size = get_col(mapped_cols$effect_size, "numeric"),
    std_error = get_col(mapped_cols$std_error, "numeric"),
    p_value = get_col(mapped_cols$p_value, "numeric"),
    n_samples = get_col(mapped_cols$n_samples, "integer"),
    stringsAsFactors = FALSE
  )

  # Normalize chromosomes
  if (standardize_chr) {
    harmonized$chromosome <- normalize_chromosome(harmonized$chromosome, allow_na = TRUE)
  }

  # Validate coordinates
  if (genome_build == "hg19") {
    valid_coords <- is_valid_coordinate(
      harmonized$chromosome,
      harmonized$position,
      genome_build = "hg19"
    )

    if (any(!valid_coords, na.rm = TRUE)) {
      n_invalid <- sum(!valid_coords, na.rm = TRUE)
      message(sprintf("Warning: %d SNPs have invalid coordinates (removed)", n_invalid))
      harmonized <- harmonized[valid_coords & !is.na(valid_coords), ]
    }
  }

  return(harmonized)
}


#' Load and Harmonize eQTL File
#'
#' Convenience wrapper to load eQTL file and harmonize in one step
#'
#' @param file_path Character, path to eQTL file
#' @param file_type Character, "csv", "tsv", or auto-detect from extension
#' @param ... Additional arguments passed to harmonize_eqtl_data()
#'
#' @return Data frame with harmonized eQTL data
#'
#' @examples
#' eqtl <- load_eqtl_file("data/ABCB1_Ast_eqtl.txt")
#'
#' @export
load_eqtl_file <- function(file_path, file_type = "auto", ...) {
  # Detect file type
  if (file_type == "auto") {
    ext <- tolower(tools::file_ext(file_path))
    file_type <- switch(ext,
      "csv" = "csv",
      "tsv" = "tsv",
      "txt" = "tsv",  # Assume tab-delimited
      stop(sprintf("Unknown file extension: %s", ext))
    )
  }

  # Load file
  eqtl_data <- switch(file_type,
    "csv" = read.csv(file_path, stringsAsFactors = FALSE),
    "tsv" = read.delim(file_path, stringsAsFactors = FALSE),
    stop(sprintf("Unknown file type: %s", file_type))
  )

  # Harmonize
  harmonized <- harmonize_eqtl_data(eqtl_data, ...)

  message(sprintf("Loaded %d SNPs from %s", nrow(harmonized), basename(file_path)))

  return(harmonized)
}
