#' Normalize Chromosome Labels
#'
#' Converts chromosome labels to standardized format (1-22, X, Y, MT)
#' without "chr" prefix. Handles mixed formats from different data sources.
#'
#' @param chr Character vector of chromosome labels
#' @param allow_na Logical, if TRUE returns NA for invalid chromosomes instead of error
#'
#' @return Character vector of normalized chromosome labels
#'
#' @details
#' This function addresses the critical v1 bug where mixed chromosome formats
#' (chr19 vs 19) caused SNP extraction mismatches. All chromosomes are normalized
#' to numeric strings (1-22) or uppercase letter codes (X, Y, MT).
#'
#' Valid inputs:
#' - "chr1", "Chr1", "CHR1" -> "1"
#' - "1" -> "1"
#' - "chrX", "x", "X" -> "X"
#' - "chrMT", "mt", "MT", "M" -> "MT"
#'
#' @examples
#' normalize_chromosome("chr19")  # Returns "19"
#' normalize_chromosome("X")      # Returns "X"
#' normalize_chromosome(c("chr1", "2", "chrX"))  # Returns c("1", "2", "X")
#'
#' @export
normalize_chromosome <- function(chr, allow_na = FALSE) {
  if (length(chr) == 0) {
    return(character(0))
  }

  # Store original for error messages
  original <- chr

  # Remove "chr" prefix (case insensitive)
  chr <- gsub("^chr", "", chr, ignore.case = TRUE)

  # Standardize to uppercase for letter chromosomes
  chr <- toupper(chr)

  # Handle mitochondrial chromosome aliases
  chr <- ifelse(chr == "M", "MT", chr)

  # Valid chromosome set for hg19
  valid_chr <- c(as.character(1:22), "X", "Y", "MT")

  # Check validity
  invalid <- !chr %in% valid_chr

  if (any(invalid)) {
    if (allow_na) {
      chr[invalid] <- NA_character_
    } else {
      invalid_values <- unique(original[invalid])
      stop(sprintf(
        "Invalid chromosome label(s): %s\nValid: %s",
        paste(invalid_values, collapse = ", "),
        paste(valid_chr, collapse = ", ")
      ))
    }
  }

  return(chr)
}


#' Check if Chromosome is Valid
#'
#' Validates chromosome labels without throwing errors
#'
#' @param chr Character vector of chromosome labels
#' @return Logical vector indicating validity
#'
#' @examples
#' is_valid_chromosome("chr19")  # TRUE
#' is_valid_chromosome("chr99")  # FALSE
#'
#' @export
is_valid_chromosome <- function(chr) {
  tryCatch({
    normalize_chromosome(chr, allow_na = TRUE)
    !is.na(normalize_chromosome(chr, allow_na = TRUE))
  }, error = function(e) {
    rep(FALSE, length(chr))
  })
}


#' Get Chromosome Lengths (hg19)
#'
#' Returns chromosome lengths from hg19/GRCh37 reference genome
#'
#' @param chr Character vector of normalized chromosome labels (optional)
#' @return If chr provided, integer vector of lengths. Otherwise, named vector of all lengths.
#'
#' @examples
#' get_chromosome_length_hg19("1")       # 249250621
#' get_chromosome_length_hg19(c("X", "Y"))
#'
#' @export
get_chromosome_length_hg19 <- function(chr = NULL) {
  # hg19/GRCh37 chromosome lengths (base pairs)
  CHR_LENGTHS_HG19 <- c(
    "1" = 249250621L, "2" = 243199373L, "3" = 198022430L,
    "4" = 191154276L, "5" = 180915260L, "6" = 171115067L,
    "7" = 159138663L, "8" = 146364022L, "9" = 141213431L,
    "10" = 135534747L, "11" = 135006516L, "12" = 133851895L,
    "13" = 115169878L, "14" = 107349540L, "15" = 102531392L,
    "16" = 90354753L, "17" = 81195210L, "18" = 78077248L,
    "19" = 59128983L, "20" = 63025520L, "21" = 48129895L,
    "22" = 51304566L, "X" = 155270560L, "Y" = 59373566L,
    "MT" = 16569L
  )

  if (is.null(chr)) {
    return(CHR_LENGTHS_HG19)
  }

  # Normalize input chromosomes
  chr <- normalize_chromosome(chr)

  # Return requested lengths
  lengths <- CHR_LENGTHS_HG19[chr]

  if (any(is.na(lengths))) {
    missing <- chr[is.na(lengths)]
    stop(sprintf("Unknown chromosome(s): %s", paste(missing, collapse = ", ")))
  }

  return(lengths)
}
