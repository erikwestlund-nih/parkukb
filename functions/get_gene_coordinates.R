#' Get Gene Coordinates from Ensembl BioMart
#'
#' Retrieves genomic coordinates for a list of genes from Ensembl BioMart,
#' with support for specific genome builds (hg19/GRCh37 or hg38/GRCh38).
#'
#' @param genes Character vector of HGNC gene symbols
#' @param genome_build Character, genome build ("hg19" or "hg38", default: "hg19")
#' @param normalize_chr Logical, apply normalize_chromosome() to output (default: TRUE)
#' @param verbose Logical, print progress messages (default: TRUE)
#'
#' @return Data frame with columns:
#'   - gene: HGNC gene symbol
#'   - chromosome: Chromosome (normalized if normalize_chr = TRUE)
#'   - gene_start: Gene start position
#'   - gene_end: Gene end position
#'   - strand: Strand (1 or -1)
#'   - ensembl_gene_id: Ensembl gene ID
#'   - description: Gene description
#'
#' @details
#' This function addresses the critical v1 bug where gene coordinates were retrieved
#' from hg38 but UK Biobank genotypes are in hg19, causing coordinate system mismatches.
#'
#' For hg19/GRCh37, connects to Ensembl's archived GRCh37 server.
#' For hg38/GRCh38, connects to current Ensembl release.
#'
#' Chromosomes are normalized to format: 1, 2, 3, ..., 22, X, Y, MT (no "chr" prefix).
#'
#' Missing genes are reported with a warning. Genes with multiple transcripts
#' return the canonical/primary coordinates.
#'
#' @examples
#' # Get hg19 coordinates for Parkinson's drug targets
#' genes <- c("SNCA", "LRRK2", "GBA", "PARK7", "PINK1", "PRKN")
#' coords_hg19 <- get_gene_coordinates(genes, genome_build = "hg19")
#'
#' # Get hg38 coordinates without chromosome normalization
#' coords_hg38 <- get_gene_coordinates(genes, genome_build = "hg38", normalize_chr = FALSE)
#'
#' @export
get_gene_coordinates <- function(genes,
                                 genome_build = "hg19",
                                 normalize_chr = TRUE,
                                 verbose = TRUE) {

  # Validate genome build
  if (!genome_build %in% c("hg19", "hg38")) {
    stop("genome_build must be 'hg19' or 'hg38'")
  }

  # Check for biomaRt package
  if (!requireNamespace("biomaRt", quietly = TRUE)) {
    stop("Package 'biomaRt' is required. Install with: install.packages('biomaRt')")
  }

  # Known gene symbol aliases that differ between genome builds
  # hg19 archive uses older gene names in some cases
  gene_aliases <- list(
    "PRKN" = "PARK2"  # PRKN renamed from PARK2 between hg19 and hg38
  )

  # Apply aliases for hg19
  original_genes <- genes
  if (genome_build == "hg19") {
    for (i in seq_along(genes)) {
      if (genes[i] %in% names(gene_aliases)) {
        if (verbose) {
          message(sprintf("Note: Using alias '%s' for '%s' (hg19 archive)", gene_aliases[[genes[i]]], genes[i]))
        }
        genes[i] <- gene_aliases[[genes[i]]]
      }
    }
  }

  if (verbose) {
    message(sprintf("Querying Ensembl BioMart for %d genes (%s)...", length(genes), genome_build))
  }

  # Connect to appropriate Ensembl version
  if (genome_build == "hg19") {
    # GRCh37 (hg19) - archived Ensembl server
    ensembl <- biomaRt::useMart(
      biomart = "ENSEMBL_MART_ENSEMBL",
      dataset = "hsapiens_gene_ensembl",
      host = "https://grch37.ensembl.org"
    )
    if (verbose) {
      message("Connected to GRCh37 archive (hg19)")
    }
  } else {
    # GRCh38 (hg38) - current Ensembl release
    ensembl <- biomaRt::useMart(
      biomart = "ensembl",
      dataset = "hsapiens_gene_ensembl"
    )
    if (verbose) {
      message("Connected to current Ensembl release (hg38)")
    }
  }

  # Query for gene coordinates
  gene_coords <- biomaRt::getBM(
    attributes = c(
      "hgnc_symbol",
      "ensembl_gene_id",
      "chromosome_name",
      "start_position",
      "end_position",
      "strand",
      "description"
    ),
    filters = "hgnc_symbol",
    values = genes,
    mart = ensembl
  )

  # Check for empty results
  if (nrow(gene_coords) == 0) {
    stop("No genes found in BioMart. Check gene symbols are valid HGNC names.")
  }

  # Rename columns to match schema
  names(gene_coords)[names(gene_coords) == "hgnc_symbol"] <- "gene"
  names(gene_coords)[names(gene_coords) == "chromosome_name"] <- "chromosome"
  names(gene_coords)[names(gene_coords) == "start_position"] <- "gene_start"
  names(gene_coords)[names(gene_coords) == "end_position"] <- "gene_end"

  # Filter to valid chromosomes (1-22, X, Y, MT)
  # BioMart sometimes returns patches, alternate loci, etc.
  valid_chr <- c(as.character(1:22), "X", "Y", "MT", "M")
  gene_coords <- gene_coords[gene_coords$chromosome %in% valid_chr, ]

  # Map alias gene names back to original names
  if (genome_build == "hg19") {
    # Create reverse mapping
    alias_to_original <- setNames(names(gene_aliases), unlist(gene_aliases))

    for (i in seq_len(nrow(gene_coords))) {
      query_gene <- gene_coords$gene[i]
      if (query_gene %in% names(alias_to_original)) {
        gene_coords$gene[i] <- alias_to_original[[query_gene]]
      }
    }
  }

  # Normalize chromosome labels if requested
  if (normalize_chr) {
    gene_coords$chromosome <- normalize_chromosome(gene_coords$chromosome, allow_na = FALSE)
  }

  # Convert strand to numeric (-1 or 1)
  gene_coords$strand <- as.integer(gene_coords$strand)

  # Reorder columns
  gene_coords <- gene_coords[, c(
    "gene", "chromosome", "gene_start", "gene_end",
    "strand", "ensembl_gene_id", "description"
  )]

  # Sort by gene name
  gene_coords <- gene_coords[order(gene_coords$gene), ]

  # Check for missing genes
  found_genes <- unique(gene_coords$gene)
  missing_genes <- setdiff(genes, found_genes)

  if (length(missing_genes) > 0) {
    warning(sprintf(
      "Could not find coordinates for %d gene(s): %s",
      length(missing_genes),
      paste(missing_genes, collapse = ", ")
    ))
  }

  # Check for duplicate genes (multiple transcripts)
  duplicated_genes <- found_genes[duplicated(found_genes)]
  if (length(duplicated_genes) > 0) {
    if (verbose) {
      message(sprintf(
        "Note: %d gene(s) have multiple entries (keeping all): %s",
        length(duplicated_genes),
        paste(unique(duplicated_genes), collapse = ", ")
      ))
    }
  }

  if (verbose) {
    message(sprintf(
      "Retrieved coordinates for %d genes (%d unique, %d total entries)",
      length(found_genes),
      length(unique(found_genes)),
      nrow(gene_coords)
    ))
  }

  # Return as data.frame (not tibble) for compatibility
  return(as.data.frame(gene_coords, stringsAsFactors = FALSE))
}


#' Get Primary Gene Coordinates
#'
#' Wrapper around get_gene_coordinates() that returns only one entry per gene,
#' selecting the canonical/primary transcript when multiple exist.
#'
#' @param genes Character vector of HGNC gene symbols
#' @param genome_build Character, genome build ("hg19" or "hg38", default: "hg19")
#' @param normalize_chr Logical, apply normalize_chromosome() to output (default: TRUE)
#' @param verbose Logical, print progress messages (default: TRUE)
#'
#' @return Data frame with one row per gene
#'
#' @details
#' When multiple transcripts exist for a gene, selects the entry with:
#' 1. Longest genomic span (end - start)
#' 2. First alphabetically by Ensembl ID (tiebreaker)
#'
#' @examples
#' genes <- c("SNCA", "LRRK2", "GBA")
#' coords <- get_primary_gene_coordinates(genes, genome_build = "hg19")
#'
#' @export
get_primary_gene_coordinates <- function(genes,
                                         genome_build = "hg19",
                                         normalize_chr = TRUE,
                                         verbose = TRUE) {

  # Get all coordinates
  all_coords <- get_gene_coordinates(
    genes = genes,
    genome_build = genome_build,
    normalize_chr = normalize_chr,
    verbose = verbose
  )

  # Calculate gene length
  all_coords$gene_length <- all_coords$gene_end - all_coords$gene_start

  # For each gene, select the longest transcript
  # (usually the canonical transcript)
  all_coords <- all_coords[order(all_coords$gene, -all_coords$gene_length, all_coords$ensembl_gene_id), ]

  # Keep first entry per gene (longest)
  primary_coords <- all_coords[!duplicated(all_coords$gene), ]

  # Remove helper column
  primary_coords$gene_length <- NULL

  # Reset row names
  rownames(primary_coords) <- NULL

  if (verbose) {
    n_duplicates <- nrow(all_coords) - nrow(primary_coords)
    if (n_duplicates > 0) {
      message(sprintf(
        "Selected primary transcript for %d gene(s) with multiple entries",
        n_duplicates
      ))
    }
  }

  return(primary_coords)
}


#' Load Gene Coordinates from File or BioMart
#'
#' Convenience function to load gene coordinates from a cached file if available,
#' or query BioMart and cache the results.
#'
#' @param genes Character vector of HGNC gene symbols
#' @param genome_build Character, genome build ("hg19" or "hg38", default: "hg19")
#' @param cache_file Character, path to cache file (default: auto-generated)
#' @param refresh Logical, force re-query even if cache exists (default: FALSE)
#' @param primary_only Logical, return only primary transcripts (default: TRUE)
#'
#' @return Data frame with gene coordinates
#'
#' @details
#' Cache file is stored in data/cached/ by default and named by genome build.
#' Set refresh = TRUE to force re-query (e.g., if gene list changes).
#'
#' @examples
#' genes <- c("SNCA", "LRRK2", "GBA", "PARK7", "PINK1", "PRKN")
#' coords <- load_gene_coordinates(genes, genome_build = "hg19")
#'
#' # Force refresh from BioMart
#' coords <- load_gene_coordinates(genes, refresh = TRUE)
#'
#' @export
load_gene_coordinates <- function(genes,
                                  genome_build = "hg19",
                                  cache_file = NULL,
                                  refresh = FALSE,
                                  primary_only = TRUE) {

  # Auto-generate cache file path if not provided
  if (is.null(cache_file)) {
    cache_dir <- file.path("data", "cached")
    if (!dir.exists(cache_dir)) {
      dir.create(cache_dir, recursive = TRUE)
    }
    cache_file <- file.path(cache_dir, sprintf("gene_coordinates_%s.rds", genome_build))
  }

  # Check if cache exists and is not being refreshed
  if (!refresh && file.exists(cache_file)) {
    message(sprintf("Loading cached gene coordinates from: %s", cache_file))
    cached_coords <- readRDS(cache_file)

    # Check if all requested genes are in cache
    missing_from_cache <- setdiff(genes, cached_coords$gene)

    if (length(missing_from_cache) == 0) {
      # All genes found in cache
      result <- cached_coords[cached_coords$gene %in% genes, ]
      message(sprintf("Found all %d genes in cache", length(genes)))
      return(result)
    } else {
      message(sprintf(
        "Cache missing %d gene(s), will re-query: %s",
        length(missing_from_cache),
        paste(missing_from_cache, collapse = ", ")
      ))
    }
  }

  # Query BioMart
  if (primary_only) {
    coords <- get_primary_gene_coordinates(
      genes = genes,
      genome_build = genome_build,
      normalize_chr = TRUE,
      verbose = TRUE
    )
  } else {
    coords <- get_gene_coordinates(
      genes = genes,
      genome_build = genome_build,
      normalize_chr = TRUE,
      verbose = TRUE
    )
  }

  # Save to cache
  saveRDS(coords, cache_file)
  message(sprintf("Cached gene coordinates to: %s", cache_file))

  return(coords)
}
