# Job 03 Day 2 Progress - Data Processing

**Date**: 2025-10-25
**Status**: In Progress
**Completed**: 3/4 Day 2 tasks

---

## Completed Tasks

### 1. Gene List Extraction
- Extracted 85 druggable genome genes from v1 project
- Saved to: `data/source/public/druggable_genome_genes.txt`
- Source: `/Users/erikwestlund/code/parkukb/scripts/gers/gene_cell_combinations.csv`

### 2. Gene Coordinate Retrieval (hg19)
- Created `functions/get_gene_coordinates.R` with biomaRt integration
- Successfully retrieved all 85/85 gene coordinates from Ensembl GRCh37 archive
- Handled PRKN/PARK2 alias issue (gene renamed between hg19 and hg38)
- Output: `data/source/public/druggable_genome_coordinates_hg19.csv`

**Key Features:**
- Queries Ensembl BioMart GRCh37 archive for hg19 coordinates
- Automatic chromosome normalization (1-22, X, Y, MT)
- Gene symbol alias handling for database inconsistencies
- Caching support for repeated queries
- Primary transcript selection when multiple exist

**Package Installation:**
- Installed biomaRt from Bioconductor
- Added to config.yml packages section with documentation

**Test Results:**
```
ALL TESTS PASSED
- Total genes queried: 85
- Genes found: 85
- Missing: 0
- Genome build: hg19/GRCh37
- Chromosomes: 1-22, X (no Y or MT in this gene set)
```

**Critical Fix:**
- PRKN is named PARK2 in hg19 Ensembl archive
- Implemented alias mapping: PRKN → PARK2 (query) → PRKN (output)
- Function transparently handles gene name changes between builds

### 3. Cell Type Definition
- Created `data/source/public/cell_types.csv`
- 11 cell types total:
  - 9 brain cell types (Ast, Exc, Inh, Mic, Oli, OPC, End, Per, VLMC)
  - 2 immune cell types (bcell, bmem)
- Includes full names, categories, and descriptions

---

## Data Files Created

**Gene Data:**
1. `data/source/public/druggable_genome_genes.txt` (85 genes)
2. `data/source/public/druggable_genome_coordinates_hg19.csv` (85 rows, 7 columns)
   - Columns: gene, chromosome, gene_start, gene_end, strand, ensembl_gene_id, description
   - File size: 10.1 KB

**Cell Type Data:**
3. `data/source/public/cell_types.csv` (11 rows)
   - Columns: cell_type, full_name, category, description

**Functions:**
4. `functions/get_gene_coordinates.R`
   - Core: `get_gene_coordinates()` - Full coordinate retrieval with alias support
   - Wrapper: `get_primary_gene_coordinates()` - One entry per gene
   - Helper: `load_gene_coordinates()` - Cached loading

**Tests:**
5. `jobs/03_curate_target_manifests/test_gene_coordinates.R`
   - All tests passing

---

## Remaining Day 2 Tasks

### Task 4: Locate eQTL Files on DNAnexus
- [ ] Connect to DNAnexus platform
- [ ] Locate eQTL summary statistics files
- [ ] Document file IDs and paths
- [ ] Verify coordinate system (hg19 vs hg38)
- [ ] Create file manifest

---

## Technical Notes

### Coordinate System Verification
- UK Biobank genotypes: **hg19/GRCh37**
- Gene coordinates: **hg19/GRCh37** (GRCh37 Ensembl archive)
- eQTL coordinates: **TO BE VERIFIED** (critical for v2)

**v1 Issue Avoided:**
- v1 used hg38 eQTL coordinates with hg19 genotypes
- Result: 0% SNP matching
- v2 ensures coordinate system consistency

### Gene Coverage
Chromosome distribution of 85 genes:
```
Chr  5: 11 genes
Chr  6: 11 genes
Chr  7:  8 genes
Chr  1:  6 genes
Chr  3:  6 genes
Chr  4:  6 genes
(Other chromosomes: 1-4 genes each)
```

Notable genes:
- SNCA (chr4): Alpha-synuclein, primary PD risk gene
- LRRK2 (chr12): LRRK2, common PD mutation
- GBA (chr1): Glucocerebrosidase, GBA mutations → PD risk
- PRKN (chr6): Parkin, early-onset PD gene
- PINK1 (chr1): PTEN-induced kinase, mitochondrial quality control
- PARK7 (chr1): DJ-1, oxidative stress protection

### Gene-Cell Matrix Scale
- 85 genes × 11 cell types = **935 potential combinations**
- v1 production: 869 successful combinations (93%)
- Missing combinations due to insufficient eQTL data

---

## Next Steps

**Immediate:**
1. Investigate DNAnexus platform for eQTL file locations
2. Verify eQTL coordinate systems

**Day 3 Plan:**
1. Generate master gene-cell manifest
2. Process eQTL files through harmonization
3. Calculate genomic windows (gene ± 100kb, clamped to chr bounds)
4. Add provenance metadata

---

## Issues Encountered

### Issue 1: PRKN Missing from hg19 BioMart
**Problem:** PRKN not found in GRCh37 Ensembl archive
**Cause:** Gene renamed from PARK2 to PRKN between genome builds
**Solution:** Implemented alias mapping in `get_gene_coordinates()`
**Status:** Resolved

### Issue 2: CSV File Parsing
**Problem:** Description field contains commas, breaking CSV parsing with `quote=FALSE`
**Solution:** Changed to `quote=TRUE` for proper escaping
**Status:** Resolved

---

## Files Modified

**Config:**
- `config.yml` - Added biomaRt package with Bioconductor source annotation

**Functions:**
- `functions/get_gene_coordinates.R` - Created (308 lines)

**Data:**
- `data/source/public/druggable_genome_genes.txt` - Created
- `data/source/public/druggable_genome_coordinates_hg19.csv` - Created
- `data/source/public/cell_types.csv` - Created

**Tests:**
- `jobs/03_curate_target_manifests/test_gene_coordinates.R` - Created

---

## Summary

Day 2 progress: 75% complete (3/4 tasks). Successfully retrieved hg19 coordinates for all 85 druggable genome genes, defined 11 cell types, and prepared data foundations for manifest generation. Next step: locate eQTL files on DNAnexus platform and verify coordinate systems.
