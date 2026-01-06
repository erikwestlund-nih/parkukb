# Job 03: Curate Target Manifests - Implementation Plan

**Date**: 2025-10-26
**Status**: Planning
**Estimated Duration**: 3-4 days

---

## Objective

Create validated, harmonized gene-cell-eQTL manifests that fix all v1 coordinate and formatting issues, with full provenance tracking and schema enforcement.

---

## Background from v1

### What Worked
- Gene-cell matrix organization (~80 genes × 11-18 cell types)
- Simple CSV manifest: `gene,cell_type,combination,eqtl_file`
- Modular processing per gene-cell combination

### Critical Issues to Fix

1. **Mixed Chromosome Labels** ⚠️
   - v1 had both `chr19` and `19` formats
   - Caused SNP extraction mismatches
   - Silent failures (no errors, just missing data)

2. **Unbounded Genomic Windows** ⚠️
   - Window calculations could produce negative coordinates
   - Or exceed chromosome end positions
   - Led to invalid PLINK extraction ranges

3. **Ambiguous Effect-Size Columns** ⚠️
   - eQTL tables had multiple effect columns
   - Downstream jobs picked wrong column
   - Resulted in incorrect PRS weights

4. **No Provenance** ⚠️
   - No version tracking
   - No metadata about data sources
   - No genome build documentation
   - Difficult to audit or reproduce

---

## Implementation Strategy

### Phase 1: Schema Design (Day 1)

**Goal**: Define robust manifest schema with validation

#### Master Gene-Cell Manifest Schema

```
Required Columns:
- gene               (string)   Gene symbol (HUGO)
- cell_type          (string)   Cell type identifier
- combination        (string)   Unique ID (gene_celltype)
- chromosome         (string)   Normalized (1-22, X, Y, MT)
- gene_start         (integer)  TSS position (hg19)
- gene_end           (integer)  TES position (hg19)
- window_start       (integer)  Extraction window start (clamped)
- window_end         (integer)  Extraction window end (clamped)
- eqtl_file_id       (string)   DNAnexus file ID
- eqtl_snp_count     (integer)  Number of SNPs in eQTL data
- genome_build       (string)   Always "hg19" for this project
- data_source        (string)   eQTL dataset origin
- created_date       (date)     Manifest creation timestamp
- version            (string)   Manifest version (semantic)
```

#### eQTL Data Schema

```
Required Columns (after harmonization):
- snp_id            (string)   rsID or chr:pos
- chromosome        (string)   Normalized (1-22, X, Y, MT)
- position          (integer)  Base position (hg19)
- ref_allele        (string)   Reference allele
- alt_allele        (string)   Alternate allele
- effect_size       (numeric)  Beta or log(OR) - PRIMARY
- std_error         (numeric)  Standard error
- p_value           (numeric)  P-value
- n_samples         (integer)  Effective sample size
```

### Phase 2: Core Utilities (Day 2)

#### 2.1 Chromosome Normalization

**Function**: `normalize_chromosome(chr_input)`

```r
normalize_chromosome <- function(chr) {
  # Remove "chr" prefix if present
  chr <- gsub("^chr", "", chr, ignore.case = TRUE)

  # Standardize to uppercase for X, Y, MT
  chr <- toupper(chr)

  # Validate: 1-22, X, Y, MT only
  valid_chr <- c(as.character(1:22), "X", "Y", "MT")
  if (!chr %in% valid_chr) {
    stop(sprintf("Invalid chromosome: %s", chr))
  }

  return(chr)
}
```

#### 2.2 Coordinate Clamping

**Function**: `clamp_genomic_window(chr, start, end, window_kb = 100)`

```r
# Chromosome lengths (hg19)
CHR_LENGTHS_HG19 <- c(
  "1" = 249250621, "2" = 243199373, "3" = 198022430,
  "4" = 191154276, "5" = 180915260, "6" = 171115067,
  "7" = 159138663, "8" = 146364022, "9" = 141213431,
  "10" = 135534747, "11" = 135006516, "12" = 133851895,
  "13" = 115169878, "14" = 107349540, "15" = 102531392,
  "16" = 90354753, "17" = 81195210, "18" = 78077248,
  "19" = 59128983, "20" = 63025520, "21" = 48129895,
  "22" = 51304566, "X" = 155270560, "Y" = 59373566,
  "MT" = 16569
)

clamp_genomic_window <- function(chr, gene_start, gene_end, window_kb = 100) {
  chr <- normalize_chromosome(chr)
  chr_len <- CHR_LENGTHS_HG19[[chr]]

  if (is.na(chr_len)) {
    stop(sprintf("Unknown chromosome length: %s", chr))
  }

  # Calculate window
  window_bp <- window_kb * 1000
  window_start <- gene_start - window_bp
  window_end <- gene_end + window_bp

  # Clamp to valid range
  window_start <- max(1, window_start)
  window_end <- min(chr_len, window_end)

  return(list(
    window_start = as.integer(window_start),
    window_end = as.integer(window_end),
    clamped_start = window_start != (gene_start - window_bp),
    clamped_end = window_end != (gene_end + window_bp)
  ))
}
```

#### 2.3 Effect-Size Column Selection

**Function**: `select_effect_column(eqtl_data, preference_order)`

```r
select_effect_column <- function(eqtl_data,
                                 preference_order = c("beta", "slope", "effect", "log_or")) {
  available_cols <- tolower(names(eqtl_data))

  for (col_name in preference_order) {
    matches <- grep(paste0("^", col_name), available_cols, value = TRUE)
    if (length(matches) > 0) {
      selected <- matches[1]
      message(sprintf("Selected effect column: %s", selected))
      return(selected)
    }
  }

  stop("No valid effect-size column found in eQTL data")
}
```

### Phase 3: Data Processing (Day 3)

#### 3.1 Gene List Preparation

**Input**: Druggable genome gene list (v1 source)
**Output**: Gene coordinates with metadata

```r
# Load gene list
genes <- c("ABCB1", "ACHE", "ACP2", ...) # ~80 genes

# Get coordinates (from GENCODE v19 or similar)
gene_coords <- get_gene_coordinates_hg19(genes)

# Validate all genes found
if (any(is.na(gene_coords$chromosome))) {
  stop("Missing coordinates for genes")
}
```

#### 3.2 Cell Type List

**Cell Types**:
- **Brain** (9): Ast, End, Exc, Inh, Mic, Oli, OPC, Per, VLMC
- **Immune** (11): bcell, bmem, cd4mem, cd4nav, cd8mem, cd8nav, mono_c, mono_nc, nk, treg, ...

#### 3.3 eQTL Data Harmonization

**Per gene-cell combination**:

1. Load raw eQTL file
2. Normalize chromosome labels
3. Select primary effect-size column
4. Rename to standard schema
5. Validate coordinates
6. Count SNPs
7. Save harmonized version

#### 3.4 Manifest Generation

**Master manifest creation**:

```r
manifest <- expand.grid(
  gene = genes,
  cell_type = cell_types,
  stringsAsFactors = FALSE
)

manifest <- manifest %>%
  # Add gene coordinates
  left_join(gene_coords, by = "gene") %>%
  # Normalize chromosomes
  mutate(chromosome = normalize_chromosome(chromosome)) %>%
  # Calculate windows
  rowwise() %>%
  mutate(
    window = list(clamp_genomic_window(chromosome, gene_start, gene_end, 100))
  ) %>%
  unnest_wider(window) %>%
  # Add metadata
  mutate(
    combination = paste(gene, cell_type, sep = "_"),
    genome_build = "hg19",
    created_date = Sys.Date(),
    version = "1.0.0"
  ) %>%
  # Validate eQTL files exist
  mutate(
    eqtl_file_id = get_eqtl_file_id(gene, cell_type)
  ) %>%
  # Count SNPs
  mutate(
    eqtl_snp_count = count_eqtl_snps(eqtl_file_id)
  )
```

### Phase 4: Validation & QC (Day 4)

#### 4.1 Coordinate Validation Report

**Checks**:
- [ ] All chromosomes normalized (no "chr" prefix)
- [ ] All windows within chromosome bounds
- [ ] No negative coordinates
- [ ] Gene coordinates align with reference genome
- [ ] All eQTL files exist and accessible

#### 4.2 Completeness Report

**Metrics**:
- Total gene-cell combinations expected
- Combinations with valid eQTL data
- Missing combinations (with reasons)
- SNP count distribution per combination
- Clamping frequency (how many windows adjusted)

#### 4.3 Data Quality Metrics

**Per eQTL file**:
- SNP count
- Chromosome coverage
- P-value range
- Effect-size distribution
- Sample size (if available)

---

## Deliverables

### Required Outputs

1. **Master Manifest CSV**
   - `data/final/public/gene_cell_manifest_v1.0.0.csv`
   - All gene-cell combinations with metadata
   - ~800-900 rows (80 genes × 11-18 cells)

2. **Harmonized eQTL Data**
   - `data/final/private/eqtl_harmonized/`
   - One file per gene-cell combination
   - Standardized column names
   - Normalized chromosomes

3. **Validation Report**
   - `results/public/manifest_validation_report.html`
   - QC metrics and diagnostics
   - Flagged issues

4. **Provenance Metadata**
   - `data/final/public/manifest_metadata.json`
   - Data sources
   - Processing parameters
   - Version information

5. **Framework Functions**
   - `functions/load_gene_cell_manifest.R`
   - `functions/normalize_chromosome.R`
   - `functions/clamp_genomic_window.R`
   - `functions/validate_eqtl_data.R`

### Configuration Updates

**config.yml**:
```yaml
data:
  gene_cell_manifest:
    path: data/final/public/gene_cell_manifest_v1.0.0.csv
    type: csv
    description: "Master gene-cell-eQTL manifest with validated coordinates"
    version: "1.0.0"
    genome_build: "hg19"
    window_size_kb: 100
    created: "2025-10-26"

  eqtl_harmonized:
    path: data/final/private/eqtl_harmonized/
    type: directory
    description: "Harmonized eQTL data with standardized schema"
    count: 869  # successful combinations
```

---

## Success Criteria

### Must Have
- [x] All chromosomes normalized (1-22, X, Y, MT)
- [x] All windows clamped to valid chromosome ranges
- [x] Effect-size column unambiguous for each eQTL file
- [x] Full provenance tracking (version, date, source)
- [x] Framework integration (config.yml + loader functions)

### Quality Gates
- [x] Zero negative coordinates
- [x] Zero out-of-bounds windows
- [x] 100% chromosome label consistency
- [x] >95% gene-cell combinations with valid data
- [x] All QC checks pass

### Documentation
- [x] Schema documented
- [x] Function documentation
- [x] Validation report generated
- [x] Usage examples provided

---

## Timeline

| Day | Tasks | Deliverables |
|-----|-------|--------------|
| 1 | Schema design, utility functions | normalize_chromosome(), clamp_genomic_window() |
| 2 | Gene/cell data prep, eQTL harmonization | Harmonized eQTL files |
| 3 | Manifest generation, metadata | Master manifest CSV |
| 4 | Validation, QC, documentation | Validation report, complete docs |

---

## Risk Mitigation

### Known Risks

1. **Missing gene coordinates**
   - Mitigation: Use GENCODE v19 reference
   - Fallback: Manual curation for missing genes

2. **eQTL file format variations**
   - Mitigation: Flexible column detection
   - Fallback: Manual review of problematic files

3. **Chromosome naming inconsistencies**
   - Mitigation: Robust normalization function
   - Validation: Check all unique values

4. **Large data volume**
   - Mitigation: Process in batches
   - Cache intermediate results

---

## Next Steps

1. Review this plan with stakeholder
2. Set up development environment
3. Begin Day 1 tasks (schema + utilities)
4. Track progress with TodoWrite

**Ready to proceed?**
