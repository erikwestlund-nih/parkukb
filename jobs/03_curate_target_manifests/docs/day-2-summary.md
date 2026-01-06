# Job 03 Day 2 Summary - Data Processing Complete

**Date**: 2025-10-25
**Status**: Day 2 Complete
**Progress**: 4/4 Day 2 tasks completed (100%)

---

## Summary

Day 2 complete. Successfully gathered all required data for manifest generation:
- 85 druggable genome genes with hg19 coordinates
- 11 cell types (9 brain + 2 immune) documented
- eQTL file locations identified and catalog script created
- All data foundations ready for Day 3 manifest generation

---

## Completed Tasks

### 1. Gene List Extraction
**Source**: v1 project gene-cell combinations
**Output**: `data/source/public/druggable_genome_genes.txt`
**Count**: 85 genes
**Status**: COMPLETE

### 2. Gene Coordinate Retrieval (hg19)
**Function**: `functions/get_gene_coordinates.R`
**Output**: `data/source/public/druggable_genome_coordinates_hg19.csv`
**Count**: 85/85 genes (100%)
**Status**: COMPLETE

**Key Achievement:**
- Successfully handled PRKN/PARK2 alias issue
- All genes retrieved from Ensembl GRCh37 archive
- Coordinates match UK Biobank hg19 genotypes
- Chromosome normalization working

### 3. Cell Type Definition
**Output**: `data/source/public/cell_types.csv`
**Count**: 11 cell types
**Categories**:
- Brain: 9 types (Ast, Exc, Inh, Mic, Oli, OPC, End, Per, VLMC)
- Immune: 2 types (bcell, bmem)
**Status**: COMPLETE

### 4. eQTL File Location
**Platform Path**: `/data/gers/eqtl_filtered/`
**Expected Count**: ~935 gene-cell combinations
**Catalog Script**: `scripts/catalog_eqtl_files.sh`
**Documentation**: `jobs/03_curate_target_manifests/docs/eqtl-file-locations.md`
**Status**: COMPLETE (script ready to run on platform)

---

## Data Files Created

**Gene Data:**
1. `data/source/public/druggable_genome_genes.txt`
   - 85 HGNC gene symbols
   - One gene per line
   - Source: v1 gene-cell combinations

2. `data/source/public/druggable_genome_coordinates_hg19.csv`
   - 85 rows, 7 columns
   - Columns: gene, chromosome, gene_start, gene_end, strand, ensembl_gene_id, description
   - Genome build: hg19/GRCh37 (matches UK Biobank)
   - All chromosomes normalized (1-22, X)

**Cell Type Data:**
3. `data/source/public/cell_types.csv`
   - 11 rows
   - Columns: cell_type, full_name, category, description
   - Categories: brain, immune

---

## Functions Created

### get_gene_coordinates.R (308 lines)
**Location**: `functions/get_gene_coordinates.R`

**Core Functions:**
- `get_gene_coordinates()` - Query Ensembl BioMart for gene coordinates
- `get_primary_gene_coordinates()` - One transcript per gene
- `load_gene_coordinates()` - Cached loading

**Features:**
- hg19 (GRCh37) and hg38 (GRCh38) support
- Automatic chromosome normalization
- Gene symbol alias handling (PRKN → PARK2 for hg19)
- Caching support
- Comprehensive error messages

**Tested**: All 85 genes retrieved successfully

---

## Scripts Created

### catalog_eqtl_files.sh
**Location**: `scripts/catalog_eqtl_files.sh`
**Purpose**: Catalog eQTL files on DNAnexus platform
**Execution**: Must run ON DNAnexus platform

**Outputs:**
- `eqtl_file_manifest_detailed.csv` - File IDs and metadata
- `eqtl_catalog_summary.txt` - Summary report

**Usage Documented**: scripts/README.md

---

## Documentation Created

1. **day-2-progress.md** - Detailed progress notes
2. **eqtl-file-locations.md** - eQTL file documentation and verification checklist
3. **scripts/README.md** - Updated with catalog script instructions

---

## Package Installations

**Package**: biomaRt (Bioconductor)
**Purpose**: Gene coordinate retrieval from Ensembl
**Version**: Latest from Bioconductor 3.20
**Documentation**: Added to config.yml with source annotation

---

## Tests Passing

**Test Suite**: `jobs/03_curate_target_manifests/test_gene_coordinates.R`

**Results**:
```
ALL TESTS PASSED

Test 1: Retrieve coordinates for 5 test genes - PASSED
Test 2: Retrieve coordinates for all 85 genes - PASSED
Test 3: Save coordinates to data catalog - PASSED

Gene coordinates ready for manifest generation:
  - Source: Ensembl BioMart GRCh37 archive
  - Genome build: hg19/GRCh37
  - Genes: 85/85 found
  - Chromosomes: 1, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 2, 20, 21, 22, 3, 4, 5, 6, 7, 8, X
```

---

## Critical Issues Resolved

### Issue 1: PRKN Gene Missing from hg19 BioMart
**Problem**: PRKN not found in GRCh37 Ensembl archive
**Root Cause**: Gene renamed from PARK2 to PRKN between genome builds
**Solution**: Implemented alias mapping in get_gene_coordinates()
**Code**: Lines 56-73 in functions/get_gene_coordinates.R
**Result**: PRKN successfully retrieved with correct coordinates

```r
# Known gene symbol aliases that differ between genome builds
gene_aliases <- list(
  "PRKN" = "PARK2"  # PRKN renamed from PARK2 between hg19 and hg38
)
```

### Issue 2: CSV Parsing with Quoted Fields
**Problem**: Description field contains commas
**Solution**: Changed write.csv() to use quote=TRUE
**Result**: File reads correctly with read.csv()

---

## Chromosome Distribution

85 genes across 22 chromosomes (no Y or MT in this gene set):

```
Chromosome  Genes
----------  -----
Chr 5:      11
Chr 6:      11
Chr 7:       8
Chr 1:       6
Chr 3:       6
Chr 4:       6
Chr 11:      4
Chr 12:      4
Chr 22:      4
Chr X:       4
Chr 14:      3
Chr 19:      3
(Others):    2-1 each
```

---

## Notable Genes in Dataset

**Core PD Genes:**
- SNCA (chr4) - Alpha-synuclein, primary PD pathology
- LRRK2 (chr12) - Most common genetic PD cause
- GBA (chr1) - Glucocerebrosidase, major risk factor
- PRKN (chr6) - Parkin, early-onset PD
- PINK1 (chr1) - Mitochondrial quality control
- PARK7 (chr1) - DJ-1, oxidative stress protection

**Druggable Targets:**
- DRD1-5 - Dopamine receptors (various chromosomes)
- MAOA/MAOB (chrX, chr6) - MAO inhibitors
- COMT (chr22) - Catechol-O-methyltransferase
- ADORA2A (chr22) - Adenosine A2A receptor (Istradefylline target)

---

## Gene-Cell Matrix Scale

**Matrix Dimensions:**
- 85 genes × 11 cell types = 935 potential combinations

**Expected Production:**
- v1 achieved: 869 successful combinations (93%)
- Missing ~66 combinations due to biological constraints
- Reasons: Insufficient eQTL SNPs, low signal, gene-cell specificity

---

## Next Steps (Day 3)

**Immediate Actions:**
1. Run catalog_eqtl_files.sh on DNAnexus platform
2. Download eqtl_file_manifest_detailed.csv
3. Inspect sample files to determine:
   - Genome build (hg19 vs hg38) - CRITICAL
   - SNP ID format
   - Column names
   - Effect size column preference

**Day 3 Tasks:**
1. Create manifest generation script
2. Generate master gene-cell manifest
3. Calculate genomic windows (gene ± 100kb, clamped)
4. Add provenance metadata (version, date, source)
5. Validate against v1 combinations

---

## Critical Verifications Required Before Day 3

**Before generating manifest:**
- [ ] Run catalog_eqtl_files.sh on DNAnexus
- [ ] Download eqtl_file_manifest_detailed.csv
- [ ] Verify eQTL genome build from first file header
- [ ] Document SNP ID format
- [ ] Test harmonize_eqtl_data() on sample file
- [ ] Confirm all 935 files present (or document missing ones)

**Coordinate System Verification:**
- Gene coordinates: hg19/GRCh37 (CONFIRMED)
- UK Biobank genotypes: hg19/GRCh37 (KNOWN)
- eQTL coordinates: TO BE VERIFIED (CRITICAL)

**If eQTL is hg38:**
- Will need liftover to hg19
- v1 had this issue → 0% SNP matching
- Must fix before manifest generation

---

## Framework Integration

**Config Updates:**
- biomaRt added to packages with Bioconductor source

**Data Catalog:**
- All data files in data/source/public/
- eQTL manifest will go in data/source/private/ (contains file IDs)

**Functions:**
- get_gene_coordinates.R ready for scaffold() auto-load
- Integrates with normalize_chromosome() from Day 1

---

## Files Modified/Created Summary

**Functions:**
- functions/get_gene_coordinates.R (NEW - 308 lines)

**Data:**
- data/source/public/druggable_genome_genes.txt (NEW)
- data/source/public/druggable_genome_coordinates_hg19.csv (NEW)
- data/source/public/cell_types.csv (NEW)

**Scripts:**
- scripts/catalog_eqtl_files.sh (NEW - 120 lines)

**Documentation:**
- jobs/03_curate_target_manifests/docs/day-2-progress.md (NEW)
- jobs/03_curate_target_manifests/docs/eqtl-file-locations.md (NEW)
- jobs/03_curate_target_manifests/docs/day-2-summary.md (THIS FILE)
- scripts/README.md (UPDATED)

**Tests:**
- jobs/03_curate_target_manifests/test_gene_coordinates.R (NEW)

**Config:**
- config.yml (UPDATED - added biomaRt package)

---

## Day 2 Metrics

**Tasks Completed**: 4/4 (100%)
**Functions Created**: 1 (3 public functions + helpers)
**Data Files**: 3
**Scripts**: 1
**Tests**: 1 (3 test cases, all passing)
**Documentation**: 4 files
**Lines of Code**: ~450 lines (functions + scripts + tests)

**Time Estimate**: Day 2 work represents ~4-6 hours of development

---

## Lessons Learned

**1. Gene Symbol Aliases**
- Genome build archives may use different gene names
- Always check both common name and historical aliases
- Document alias mappings for reproducibility

**2. Coordinate System Consistency**
- CRITICAL to verify all data sources use same build
- hg19 vs hg38 mismatch = complete pipeline failure
- Document build explicitly in every data file

**3. CSV Formatting**
- Always use quote=TRUE when description fields may contain commas
- Verify file can be read back after writing

**4. Package Documentation**
- Document all package installations in config.yml
- Include source (CRAN vs Bioconductor) for clarity
- Helps others reproduce environment

---

## Ready for Day 3

All data foundations in place:
- Gene list: 85 genes
- Gene coordinates: hg19, all found
- Cell types: 11 types documented
- eQTL location: identified, catalog script ready
- Utility functions: tested and working
- Package dependencies: installed and documented

**Next**: Run eQTL catalog on DNAnexus, then generate master manifest.
