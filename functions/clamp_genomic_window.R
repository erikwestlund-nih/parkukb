#' Clamp Genomic Window to Valid Chromosome Bounds
#'
#' Calculates genomic extraction window around a gene and clamps coordinates
#' to valid chromosome ranges. Prevents negative coordinates and positions
#' beyond chromosome ends.
#'
#' @param chr Character vector, chromosome labels (will be normalized)
#' @param gene_start Integer vector, gene transcription start sites
#' @param gene_end Integer vector, gene transcription end sites
#' @param window_kb Numeric, window size in kilobases (default: 100)
#' @param genome_build Character, genome build ("hg19" only currently supported)
#'
#' @return Data frame with columns:
#'   - window_start: Clamped window start position
#'   - window_end: Clamped window end position
#'   - clamped_start: Logical, TRUE if start was clamped
#'   - clamped_end: Logical, TRUE if end was clamped
#'   - original_window_start: Unclamped start (for debugging)
#'   - original_window_end: Unclamped end (for debugging)
#'
#' @details
#' This function addresses the critical v1 bug where window calculations could
#' produce negative coordinates or positions beyond chromosome ends, causing
#' invalid PLINK extraction ranges.
#'
#' The function:
#' 1. Normalizes chromosome labels
#' 2. Calculates window boundaries (gene ± window_kb)
#' 3. Clamps to valid range [1, chromosome_length]
#' 4. Tracks whether clamping occurred
#'
#' @examples
#' # Normal case (no clamping)
#' clamp_genomic_window("chr19", 100000, 120000, window_kb = 10)
#'
#' # Near chromosome start (start clamped to 1)
#' clamp_genomic_window("1", 5000, 10000, window_kb = 10)
#'
#' # Near chromosome end (end clamped to chromosome length)
#' clamp_genomic_window("MT", 15000, 16000, window_kb = 10)
#'
#' # Vectorized
#' clamp_genomic_window(
#'   chr = c("1", "X"),
#'   gene_start = c(100000, 200000),
#'   gene_end = c(120000, 220000),
#'   window_kb = 100
#' )
#'
#' @export
clamp_genomic_window <- function(chr, gene_start, gene_end,
                                  window_kb = 100,
                                  genome_build = "hg19") {
  # Validate genome build
  if (genome_build != "hg19") {
    stop("Only hg19/GRCh37 is currently supported")
  }

  # Ensure equal lengths
  n <- length(chr)
  if (length(gene_start) != n || length(gene_end) != n) {
    stop("chr, gene_start, and gene_end must have same length")
  }

  # Normalize chromosomes
  chr <- normalize_chromosome(chr)

  # Get chromosome lengths
  chr_lengths <- get_chromosome_length_hg19(chr)

  # Validate gene coordinates
  if (any(gene_start < 1, na.rm = TRUE)) {
    stop("gene_start must be >= 1")
  }

  if (any(gene_end > chr_lengths, na.rm = TRUE)) {
    invalid <- which(gene_end > chr_lengths)
    stop(sprintf(
      "gene_end exceeds chromosome length for:\n%s",
      paste(sprintf("  chr%s: %d > %d", chr[invalid], gene_end[invalid], chr_lengths[invalid]),
            collapse = "\n")
    ))
  }

  if (any(gene_start > gene_end, na.rm = TRUE)) {
    stop("gene_start must be <= gene_end")
  }

  # Calculate window
  window_bp <- window_kb * 1000
  original_window_start <- gene_start - window_bp
  original_window_end <- gene_end + window_bp

  # Clamp to valid range [1, chromosome_length]
  window_start <- pmax(1, original_window_start)
  window_end <- pmin(chr_lengths, original_window_end)

  # Track clamping
  clamped_start <- window_start != original_window_start
  clamped_end <- window_end != original_window_end

  # Combined clamping flag (TRUE if either start or end was clamped)
  clamped <- clamped_start | clamped_end

  # Return as data frame
  result <- data.frame(
    window_start = as.integer(window_start),
    window_end = as.integer(window_end),
    clamped_start = clamped_start,
    clamped_end = clamped_end,
    clamped = clamped,
    original_window_start = as.integer(original_window_start),
    original_window_end = as.integer(original_window_end),
    stringsAsFactors = FALSE
  )

  return(result)
}


#' Validate Genomic Coordinates
#'
#' Checks if genomic coordinates are valid for a given chromosome
#'
#' @param chr Character vector, chromosome labels
#' @param start Integer vector, start positions
#' @param end Integer vector, end positions (optional)
#' @param genome_build Character, genome build (default: "hg19")
#'
#' @return Logical vector indicating validity
#'
#' @examples
#' is_valid_coordinate("1", 100000)  # TRUE
#' is_valid_coordinate("1", -100)    # FALSE
#' is_valid_coordinate("1", 100000, 300000000)  # FALSE (exceeds chr length)
#'
#' @export
is_valid_coordinate <- function(chr, start, end = NULL, genome_build = "hg19") {
  if (genome_build != "hg19") {
    stop("Only hg19/GRCh37 is currently supported")
  }

  # Normalize chromosomes (allow NA to handle invalid)
  chr_norm <- normalize_chromosome(chr, allow_na = TRUE)

  # Get chromosome lengths
  chr_lengths <- get_chromosome_length_hg19()

  # Check start validity
  valid <- !is.na(chr_norm) &
           start >= 1 &
           start <= chr_lengths[chr_norm]

  # Check end if provided
  if (!is.null(end)) {
    valid <- valid &
             end >= start &
             end <= chr_lengths[chr_norm]
  }

  return(valid)
}


#' Calculate Window Coverage
#'
#' Calculates what percentage of the requested window was achieved after clamping
#'
#' @param gene_start Integer vector, gene start positions
#' @param gene_end Integer vector, gene end positions
#' @param window_start Integer vector, clamped window start
#' @param window_end Integer vector, clamped window end
#' @param window_kb Numeric, requested window size in kb
#'
#' @return Numeric vector of coverage percentages (0-100)
#'
#' @examples
#' # Full coverage (no clamping)
#' calculate_window_coverage(100000, 120000, 90000, 130000, 10)  # 100
#'
#' # Partial coverage (clamping occurred)
#' calculate_window_coverage(5000, 10000, 1, 20000, 10)  # ~60
#'
#' @export
calculate_window_coverage <- function(gene_start, gene_end,
                                      window_start, window_end,
                                      window_kb) {
  # Requested window size (both sides)
  requested_bp <- window_kb * 1000 * 2

  # Actual window achieved
  actual_bp <- (window_end - window_start) - (gene_end - gene_start)

  # Coverage percentage
  coverage <- (actual_bp / requested_bp) * 100

  # Clamp to [0, 100]
  coverage <- pmin(100, pmax(0, coverage))

  return(coverage)
}
