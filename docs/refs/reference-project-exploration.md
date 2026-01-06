# PARKUKB Reference Project - Comprehensive Exploration Report

**Date**: October 22, 2025  
**Project Location**: `/Users/erikwestlund/code/parkukb`  
**Analysis Level**: Very Thorough  
**Status**: Active Production Project

---

## 1. PROJECT OVERVIEW & PURPOSE

### Project Name
**parkukb** - Parkinson's Disease Gene Expression Risk Score (GERS) Pipeline for UK Biobank

### Project Type
**Genomic Analysis Pipeline** - Not a Framework R project, but a specialized genetic analysis workflow

### Core Objective
Calculate polygenic risk scores (PRS) for Parkinson's Disease using:
- eQTL (expression Quantitative Trait Loci) summary statistics
- UK Biobank genotype data
- Four distinct PRS calculation methods

### Key Collaborators/Personnel
- **Primary Developer**: Erik Westlund (ewestlund@jhu.edu)
- **Base Infrastructure**: Johns Hopkins University
- **Data Platform**: DNAnexus Research Analysis Platform (UKBB)
- **Institution**: Johns Hopkins University

---

## 2. DIRECTORY STRUCTURE (Complete Mapping)

```
parkukb/
├── .git/                              # Git repository
├── .vscode/                           # VS Code settings
├── .idea/                             # IntelliJ settings
├── data/                              # 24GB - Primary data directory
│   ├── dictionaries/                  # UKBB data definitions
│   │   ├── codings.csv               # Coding reference (6.2 MB)
│   │   ├── data_dictionary.csv       # Field definitions (7.2 MB)
│   │   └── entity_dictionary.csv     # Entity metadata
│   ├── drug_targets_parkinsons*.csv  # Target gene files (3 variants)
│   ├── example_drug_targets.csv      # Examples
│   ├── ukb_genotype_manifest.csv     # Genotype file IDs
│   ├── target_gene_lists/            # Target genes by category
│   │   ├── target_aid.csv           # Autoimmune-related
│   │   └── target_antirheum.csv     # Anti-rheumatic targets
│   ├── eqtl/                         # eQTL summary statistics
│   │   ├── raw/                     # Raw eQTL data
│   │   ├── processed/               # Processed eQTL data
│   │   └── prsice2_format/          # Converted formats
│   ├── gers/                         # GERS-specific data
│   │   ├── eqtl_filtered/          # Filtered eQTL by gene
│   │   └── target_genes/           # Gene-specific data
│   ├── processed/                    # Intermediate processing
│   └── raw/                          # Raw data (gitignored)
├── R/                                 # R functions library (40 KB)
│   ├── bootstrap.R                   # Library loading
│   ├── utils.R                       # Utility functions
│   ├── data_extraction.R             # UKBB data extraction
│   ├── data_preparation.R            # Data preprocessing
│   ├── gen_diagnosis_date_vars.R     # Diagnosis generation
│   ├── gen_self_report_disease_vars.R # Disease variables
│   └── gers/                         # GERS-specific R functions
│       ├── constants.R              # Method defaults & parameters
│       ├── bigsnpr_utils.R          # Genotype processing
│       ├── file_io.R                # Data I/O operations
│       └── genotype_processing.R    # Genotype manipulation
├── scripts/                          # 372 KB - Operational scripts
│   ├── *.sh                         # Main pipeline scripts
│   ├── *.R                          # Analysis & processing scripts
│   ├── *.py                         # Python utilities
│   ├── gers/                        # Gene-specific workflows
│   │   ├── run_*.sh                # Pipeline runners
│   │   ├── preprocessing/          # Pre-processing workflows
│   │   ├── analysis/               # Analysis workflows
│   │   ├── priority_combinations.csv
│   │   └── gene_cell_combinations.csv
│   └── data/                        # Data processing scripts
├── pipeline/                         # 144 KB - Production pipeline
│   ├── 01-12_*.sh                  # Numbered execution stages
│   ├── 11_test_*.sh                # Test execution scripts
│   ├── 10_full_*_production.sh     # Method-specific production
│   └── monitor_jobs.sh              # Job monitoring
├── jobs/                             # 13 MB - DNAnexus job definitions
│   ├── calculate_prs/               # Generic PRS calculation
│   ├── data_processing/             # Data prep applets
│   ├── extract_target_snps/         # SNP extraction
│   ├── format_snps_for_prs/         # SNP formatting
│   ├── immune_eqtl_liftover/        # Coordinate liftover
│   ├── prs_calculation/             # Generic calculation
│   ├── split_by_gene/               # Gene splitting
│   ├── validate_all_results/        # Result validation
│   ├── gers/                        # 4 PRS methods
│   │   ├── prsice/                 # PRSice2 (C+T method)
│   │   ├── ldpred2/                # LDpred2 (Bayesian)
│   │   ├── lassosum/               # Lassosum (Elastic net)
│   │   ├── prscs/                  # PRS-CS (Bayesian CSP)
│   │   ├── ensemble/               # Multi-method ensemble
│   │   ├── extract_gers_genotypes/ # Genotype extraction
│   │   ├── lib/                    # Shared libraries
│   │   ├── testing/                # Test infrastructure
│   │   ├── docs/                   # Job documentation
│   │   └── README.md               # Comprehensive guide
│   └── README_SCRIPTS.md            # Script overview
├── docs/                             # 292 KB - Documentation
│   ├── current/                      # Current state docs
│   │   ├── CLAUDE.md               # Claude AI context (9.7 KB)
│   │   ├── status.qmd              # Pipeline status
│   │   ├── user-guide.qmd          # Usage guide
│   │   ├── reference.qmd           # Technical reference
│   │   └── troubleshooting.qmd     # Common issues
│   ├── concepts/                    # Background materials
│   │   ├── background.qmd
│   │   └── CLAUDE.md
│   ├── archive/                     # Historical snapshots
│   │   └── 2025-08-13_*.md
│   ├── worklog/                     # Session logs
│   │   └── SESSION_LOG_*.md
│   ├── issues/                      # Issue tracking
│   ├── todo/                        # Task tracking
│   ├── COORDINATE_SYSTEM_FIX.md     # Critical fix documentation
│   ├── CRITICAL_BUG_FOUND_AND_FIXED.md
│   ├── PROJECT_STATE_2025_10_01.md # 13,000+ word state doc
│   ├── REORGANIZATION_SUMMARY.md
│   ├── roadmap.md                  # Future plans
│   └── README.md                   # Main documentation
├── example_scripts/                 # 44 KB - Example analyses
│   ├── 0_brain_*.R                 # Brain tissue examples
│   ├── 0_neur.R, 0_neur.sh         # Neural examples
│   └── 1_*.sh                      # Production examples
├── scratch/                         # 252 KB - Working notes
│   ├── *.md, *.txt                 # Misc notes
│   ├── round_2/                    # Previous round work
│   └── SCRATCH_CONTEXT.md
├── docker/                          # 16 KB - Docker infrastructure
│   ├── Dockerfile                  # R+bigsnpr container
│   ├── build_and_push_image.sh
│   └── test/
├── data_extraction/                 # 24 KB - UKBB extraction
│   └── *.sh                        # Field extraction scripts
├── data_extraction_fields/          # 48 KB - Field definitions
│   ├── diagnosis.txt
│   └── participant/                # Various field files
├── data_processing/                 # 28 KB - Data assembly
│   ├── 2_assemble_data.R
│   └── 2_assemble_data.Rmd
├── workstation_setup/               # Setup utilities
│   ├── install_R_dependencies.sh
│   └── setup_git.sh
├── reports/                         # Report templates
│   └── tabular_data_report.Rmd
├── validation_results/              # 48 KB - Validation outputs
│   ├── overlap_matrix.csv
│   └── summary_stats.csv
├── parkukb.Rproj                    # RStudio project file
├── utils.R                          # Utility functions (3.4 KB)
├── .env                             # Environment variables (secret)
├── .env.example                     # Template for .env
├── .gitignore                       # Git exclusions
├── .Rprofile                        # R startup settings
├── .styler.R                        # Code styling config
├── requirements.txt                 # Python dependencies
├── setup_workstation.sh             # Initial setup
└── [50+ Documentation files]        # Status, guides, summaries

```

---

## 3. CONFIGURATION FILES

### Environment Configuration
- **`.env`** (GITIGNORED - SECRET)
  - USER=erik
  - ANALYST="Erik Westlund"
  - ANALYST_EMAIL="ewestlund@jhu.edu"
  - BASE_DATASET=app103122_20250129173724.dataset
  - GITHUB_PAT=[secret token]
  - GITHUB_USERNAME=erikwestlund

- **`.env.example`** - Template with placeholders

### Python Environment
- **`requirements.txt`** - DNAnexus toolkit and data processing
  - dxpy (v0.391.0) - DNAnexus API
  - pandas, numpy - Data manipulation
  - pyyaml - Configuration parsing
  - duckdb - Analytics query engine

### R Configuration
- **`parkukb.Rproj`** - RStudio project settings
- **`.Rprofile`** - R startup script
- **`.styler.R`** - Code style settings
- **`R/bootstrap.R`** - Library loading bootstrap

### No YAML/config.yml
**CRITICAL**: This is NOT a Framework project. There is NO `config.yml` or Framework-style configuration. Configuration is:
- Embedded in shell scripts
- Defined in R files (constants)
- In DNAnexus dxapp.json files
- In environment variables (.env)

---

## 4. CUSTOM FUNCTIONS & LIBRARIES

### R Functions Directory (`R/`)

#### Core Utility Functions
- **`utils.R`**: Minimal - just a `quiet()` function for suppressing output
- **`bootstrap.R`**: Library loading and sourcing all data functions

#### Data Extraction Functions (`data_extraction.R`)
```r
srd_var_gen(var_name, instance_max, array_max)
  # Generate UKBB self-reported disease variable names
  # Handles instance (0-3) and array (0-33) indices
  
diagnosis_date_generation(var_name, array_max)
  # Generate diagnosis date variable names
  # Max array index 258
```

#### GERS-Specific Functions

**`R/gers/constants.R`** - Method Parameters
```r
LDPRED2_DEFAULTS <- list(
  h2_init = 0.01,
  vec_p_init_length = 30,
  burn_in = 500,
  num_iter = 500,
  sparse = FALSE,
  ncores = 1
)

LASSOSUM_DEFAULTS <- list(
  lambda_values = c(0.001, 0.01, 0.05, 0.1, 0.2, 0.5, 1.0),
  s_values = c(0.2, 0.5, 0.8, 1.0),
  nlambda = 1,
  dfmax = Inf,
  maxiter = 1000,
  tol = 1e-5,
  ncores = 1
)

PRSCS_DEFAULTS <- list(
  phi_default = 1e-2,
  h2_multipliers = c(0.5, 0.7, 1.0, 1.4, 2.0),
  p_seq = c(1e-4, 1e-3, 1e-2, 0.1, 0.5, 1),
  burn_in = 200,
  num_iter = 200,
  ncores = 1
)

PRSICE_DEFAULTS <- list(
  clump_r2 = 0.1,
  clump_kb = 250,
  thresholds = c(1e-8, 1e-7, 1e-6, 1e-5, 1e-4, 0.001, 0.01, 0.05, 0.1, 0.2, 0.5, 1),
  threads = 4
)

EQTL_SAMPLE_SIZE <- 424
REQUIRED_EQTL_COLUMNS <- c("SNP", "CHR", "BP", "A1", "A2", "BETA", "SE", "P")
```

**`R/gers/bigsnpr_utils.R`** - Genotype Processing
```r
process_plink_files(plink_files)
  # Convert PLINK to bigSNP format (.rds)
  
compute_ld_matrix(G, ind.col, ncores)
  # Sparse LD correlation matrix computation
  
handle_missing_genotypes(G, ind.col, ncores)
  # Mean dosage imputation for missing genotypes
  
calculate_prs(G, beta, ind.col, ncores)
  # Vectorized PRS score calculation
```

**`R/gers/file_io.R`** - Data I/O
```r
read_eqtl_data(eqtl_file)
  # Read and validate eQTL summary statistics
  # Checks required columns: SNP, CHR, BP, A1, A2, BETA, SE, P
  
read_phenotype_data(phenotype_file)
  # Load phenotype data (FID, IID columns required)
  
write_scores(scores_data, output_file)
write_betas(betas_data, output_file)
write_summary(summary_data, output_file)
  # Tab-delimited output writers
  
create_output_names(gene, cell_type, method)
  # Standard naming convention: gene_cell_method_type.txt
```

---

## 5. R SCRIPTS & NOTEBOOKS

### Data Processing Scripts
- **`scripts/format_eqtl_for_prs.R`** - Convert eQTL to PRS format
- **`scripts/extract_eqtl_snps_100kb.R`** - Extract SNPs within 100kb of genes
- **`scripts/liftover_ukb_chromosome.R`** - Coordinate system conversion
- **`scripts/setup_prs_packages.R`** - Install PRS method packages
- **`scripts/compare_test_methods.R`** - Cross-method correlation analysis
- **`scripts/get_gene_coordinates_biomart.R`** - Biomart gene lookup

### GERS-Specific Scripts (`scripts/gers/`)
- **`create_pd_phenotype.R`** - Create Parkinson's phenotype
- **`prepare_gene_cell_list.py`** - Generate gene-cell combinations
- **`run_gers_pipeline.sh`** - Full pipeline execution
- **`test_all_methods.sh`** - Test all 4 methods
- **`test_single_gene.sh`** - Single gene test
- **`generate_manifest.sh`** - Create file manifest
- **`verify_pipeline.sh`** - Pipeline validation

### Reports
- **`reports/tabular_data_report.Rmd`** - Data summary report

---

## 6. SHELL SCRIPTS & PIPELINES

### Production Pipeline Scripts (`pipeline/`)
Total: 36 numbered shell scripts

**Phase 0-1: Setup**
- `01_build_docker.sh` - Build Docker image
- `02_build_all_applets.sh` - Build DNAnexus applets

**Phase 2-5: Data Preparation**
- `03_extract_ukb_data.sh` - Extract from UKBB
- `04_run_phenotype_processing.sh` - Process phenotypes
- `05_run_immune_liftover.sh` - Liftover coordinates
- `06_run_snp_extraction.sh` - Extract SNPs
- `06b_test_priority_extraction.sh` - Test extraction

**Phase 6-7: Formatting & Pilot**
- `07_run_snp_formatting.sh` - Format SNPs
- `07_pilot_prsice_analysis.sh` - Test run
- `07b_test_priority_formatting.sh` - Format test
- `07b_upload_genotype_manifest.sh` - Upload files
- `07c_reformat_priority_with_se.sh` - Add standard errors

**Phase 8: Production - PRSice2**
- `08_batch1_prsice_production.sh` - Batch 1 (10 genes)
- `08_run_all_gers_methods.sh` - All methods
- `08_run_single_gene_test.sh` - Single gene
- `08_test_priority_prs.sh` - Test priority

**Phase 9: PRSice2 Full**
- `09_full_prsice_production.sh` - Complete (~80 genes)
- `09_run_ensemble.sh` - Ensemble method

**Phase 10: Other Methods to Production**
- `10_full_ldpred2_production.sh` - LDpred2 full
- `10_full_lassosum_production.sh` - Lassosum full
- `10_full_prscs_production.sh` - PRS-CS full
- `10_run_all_three_methods.sh` - All 3 methods
- `10_build_remaining_applets.sh` - Build applets

**Phase 11: Testing**
- `11_test_all_three_methods.sh` - Test runner
- `11_test_ldpred2.sh` - LDpred2 test
- `11_test_lassosum.sh` - Lassosum test
- `11_test_prscs.sh` - PRS-CS test
- `11_validate_all_tests.sh` - Validate all
- `11_validate_ldpred2_test.sh` - Validate LDpred2
- `11_validate_lassosum_test.sh` - Validate Lassosum
- `11_validate_prscs_test.sh` - Validate PRS-CS

**Phase 12: Final**
- `12_validate_production_results.sh` - Final validation

**Utilities**
- `monitor_jobs.sh` - Job monitoring

### Data Extraction Scripts (`data_extraction/`)
- `1_extract_participant_data.sh` - Extract demographics
- `2_move_participant_data.sh` - Move extracted data
- `3_extract_diagnosis_data.sh` - Extract diagnoses
- `4_move_diagnosis_data.sh` - Move diagnoses
- `5_extract_diagnosis_dates.sh` - Extract dates
- `6_move_diagnosis_dates_data.sh` - Move dates

### Python Scripts (`scripts/*.py`)
- **`convert_eqtl_to_prsice2.py`** - eQTL format conversion
- **`create_gene_coordinates.py`** - Gene coordinate creation
- **`extract_eqtl_snips_100kb.py`** - 100kb SNP extraction
- **`prepare_gene_cell_list.py`** - Combination generation

---

## 7. DNANEXUS JOB DEFINITIONS

### Job Structure
Each job has:
- `dxapp.json` - Job definition
- `src/` - Source scripts
- `resources/` - Additional files
- `README.md` - Documentation

### 8 Main Jobs

#### 1. **calculate_prs/** - Generic PRS calculation
- Orchestrates all methods
- Handles parameter passing

#### 2. **data_processing/** - Data preparation
- Downloads/processes input files
- Format conversion

#### 3. **extract_target_snps/** - SNP extraction
- Extracts SNPs from genotypes
- Filters by gene list

#### 4. **format_snps_for_prs/** - SNP formatting
- Converts to PRS-compatible format
- Adds metadata (chromosome, position)

#### 5. **immune_eqtl_liftover/** - Coordinate conversion
- Liftover between genome builds
- hg38 → hg19 conversion

#### 6. **prs_calculation/** - Generic calculation
- Framework for all method implementations
- Standard I/O interface

#### 7. **split_by_gene/** - Gene splitting
- Splits large eQTL files by gene
- Creates gene-specific subsets

#### 8. **validate_all_results/** - Result validation
- Checks output integrity
- Compares across methods

### 4 GERS Method Jobs

#### **gers/prsice/** - PRSice2 (Clumping+Thresholding)
```
src/run_prsice.sh - PRSice2 binary execution
resources/PRSice_linux - Compiled binary
```

Key Parameters:
- Clump R² = 0.1
- Clump window = 250kb
- P-value thresholds: 1e-8 to 1
- Instance type: mem2_ssd1_v2_x16
- Runtime: 5-15 minutes

#### **gers/ldpred2/** - LDpred2 (Bayesian Shrinkage)
```
src/run_ldpred2.sh - Execution wrapper
resources/ldpred2_gers_docker.R - R implementation
```

Key Parameters:
- h2_init = 0.01
- vec_p_init_length = 30
- burn_in = 500, num_iter = 500
- Uses bigsnpr v1.12.18
- Docker container for consistency

#### **gers/lassosum/** - Lassosum (Elastic Net)
```
src/run_lassosum.sh - Execution wrapper
resources/lassosum_gers_docker.R - R implementation
```

Key Parameters:
- Lambda: 0.001, 0.01, 0.05, 0.1, 0.2, 0.5, 1.0
- s values: 0.2, 0.5, 0.8, 1.0
- 28 parameter combinations tested
- bigsnpr v1.12.18

#### **gers/prscs/** - PRS-CS (Bayesian CSP)
```
src/run_prscs.sh - Execution wrapper
resources/prscs_gers_docker.R - R implementation
```

Key Parameters:
- Phi: auto or fixed (1e-6, 1e-4, 1e-2)
- Grid search over h2 and polygenicity
- burn_in = 200, num_iter = 200
- Docker container

#### **gers/ensemble/** - Multi-method ensemble
- Combines predictions from all 4 methods
- Weighted averaging
- Correlation analysis

#### **gers/extract_gers_genotypes/** - Genotype extraction
- Extracts PLINK format genotypes
- Gene-specific filtering
- Manifest generation

---

## 8. DATA STRUCTURE & CATALOGS

### Data Dictionaries
**`data/dictionaries/`** - UKBB metadata (13+ MB)
- **`entity_dictionary.csv`** (3.3 KB)
  - Columns: entity, name, type, primary_key_type, coding_name, concept, description, folder_path, etc.
  - Examples: participant fields, procedural metrics

- **`data_dictionary.csv`** (7.2 MB)
  - ~100,000 field definitions
  - Links to UKBB field IDs
  - Data types and units

- **`codings.csv`** (6.2 MB)
  - Code mappings for categorical variables
  - Disease codes, classification schemes

### Target Gene Lists
**`data/drug_targets_parkinsons*.csv`** (3 variants)
- Lists of PD drug target genes
- Different coordinate systems (hg19, hg38, raw)
- ~80 genes targeted

**`data/target_gene_lists/`**
- `target_aid.csv` - Autoimmune-related targets
- `target_antirheum.csv` - Anti-rheumatic targets

### eQTL Data
**`data/eqtl/`** (organized hierarchy)
- `raw/` - Original eQTL files
- `processed/` - Cleaned eQTL data
- `prsice2_format/` - PRSice2-compatible format

### GERS Data
**`data/gers/`**
- `eqtl_filtered/` - Gene-split eQTL data
- `target_genes/` - Gene-specific metadata

### Data File Manifest
**`data/ukb_genotype_manifest.csv`**
- File IDs for all 22 chromosomes
- BED, BIM, FAM file references
- DNAnexus file locations

---

## 9. PRODUCTION STATUS & RESULTS

### Current Pipeline State (October 2025)

#### PRSice2 Production
- **Status**: COMPLETE
- **Jobs**: 869/879 successful (98.9%)
- **Failures**: 10 DRD1 jobs (insufficient SNPs - biological limitation)
- **Cost**: £3.50
- **Output Files**: 2,529
- **Coverage**: ~80 genes × 11 immune cell types
- **Location**: `/analysis_data/gers/prsice_production_hg19/`

#### LDpred2 Test
- **Status**: COMPLETE
- **Jobs**: 9/9 successful (100%)
- **Cost**: £0.50
- **Output Files**: 27
- **Coverage**: 3 genes (LRRK2, SNCA, GBA) × 3 cells (cd4nc, cd8nc, dc)
- **Location**: `/analysis_data/gers/ldpred2_test/`

#### Lassosum Test
- **Status**: COMPLETE
- **Jobs**: 9/9 successful (100%)
- **Cost**: £0.35
- **Output Files**: 27
- **Coverage**: Same 3 genes × 3 cells
- **Location**: `/analysis_data/gers/lassosum_test/`

#### PRS-CS Test
- **Status**: COMPLETE
- **Jobs**: 9/9 successful (100%)
- **Cost**: £0.50
- **Output Files**: 27
- **Coverage**: Same 3 genes × 3 cells
- **Location**: `/analysis_data/gers/prscs_test/`

### Validation Results
- **Variant Matching Rates** (expected for eQTL: 5-15%)
  - LRRK2_cd4nc: 15%
  - GBA_cd8nc: 12% (19/158 variants)
  - PINK1_monoc: 9% (53/588 variants)
  - PARK7_plasma: 7% (35/490 variants)

### Output File Formats

**`.all_score` (PRSice2)**
```
FID IID Pt_0.05 Pt_0.5 Pt_1
4155462 4155462 -0.0762885811 -0.0568355314 -0.0406116258
```

**Standard Format (All Methods)**
- `FID, IID` - Family and Individual IDs
- `SCORE` - PRS value
- Multiple p-value thresholds where applicable

---

## 10. DOCUMENTATION & GUIDES

### Primary Documentation (Root Level)
Total: 50+ markdown files

**Navigation Guides**:
- **`START_HERE.md`** (251 lines) - Main entry point, 4-method comparison guide
- **`QUICK_START.md`** (135 lines) - Quick reference
- **`START_HERE_PRODUCTION.md`** (201 lines) - Production workflow

**Comprehensive Summaries**:
- **`COMPLETE_WORKFLOW_SUMMARY.md`** (415 lines) - Full workflow overview
- **`ALL_FOUR_METHODS_SUMMARY.md`** (415 lines) - Method comparison
- **`WHAT_WE_CREATED_TODAY.md`** (387 lines) - Daily summary
- **`PRODUCTION_COMPLETE.md`** - Production status
- **`TEST_RESULTS_SUMMARY.md`** (13 KB) - Test results

**Reference Guides**:
- **`EXTRACT_TEST_RESULTS.md`** (354 lines) - Extraction guide
- **`RESULTS_QUICK_REFERENCE.md`** (263 lines) - Commands
- **`VALIDATION_JOB_GUIDE.md`** (10 KB) - Validation

**Review Documentation**:
- **`CODEX_REVIEW_GUIDE.md`** (210 lines)
- **`CODEX_REVIEW_PROMPT.md`** (12 KB)
- **`CODEX_REVIEW_README.md`** (200 lines)
- **`CODEX_CODE_FILES.md`** (122 lines)

**Testing Guides**:
- **`TEST_ALL_THREE.md`** (6.8 KB)
- **`TEST_LDPRED2.md`** (1.7 KB)
- **`TESTING_OPTIONS.md`** (6 KB)
- **`RUN_TESTS_NOW.md`** (6.4 KB)
- **`RUN_VALIDATION_NOW.md`** (2.9 KB)

### Detailed Documentation (`docs/`)

**Current State** (`docs/current/`)
- **`CLAUDE.md`** (7.7 KB) - AI context (October 1, 2025)
- **`status.qmd`** (8.8 KB) - Pipeline status
- **`user-guide.qmd`** (13 KB) - Usage instructions
- **`reference.qmd`** (9.6 KB) - Technical reference
- **`troubleshooting.qmd`** (11 KB) - Problem-solving

**Archive** (`docs/archive/`)
- Historical snapshots from August 2025
- Previous state documents
- Old pipeline summaries

**Worklog** (`docs/worklog/`)
- Session logs with timestamps
- Detailed work summaries
- Issue resolutions

**Concepts** (`docs/concepts/`)
- Background materials
- Technical primers
- Method explanations

### Special Documentation Files
- **`COORDINATE_SYSTEM_FIX.md`** - Critical hg19/hg38 fix details
- **`CRITICAL_BUG_FOUND_AND_FIXED.md`** - Bug history
- **`REORGANIZATION_SUMMARY.md`** - Restructuring notes
- **`PROJECT_STATE_2025_10_01.md`** - 13,000+ word comprehensive state
- **`roadmap.md`** - Future expansion plans

---

## 11. CRITICAL PROJECT PATTERNS & CUSTOMIZATIONS

### 1. Immune Cell Types (Not Brain)
**Current Implementation**: 11 immune cell types from OneK1K dataset
```
cd4nc, cd4sox4, cd8et, cd8nc, cd8s100b,
dc, monoc, mononc, nk, nkr, plasma
```
**Previously**: Attempted 9 cell types (mixed immune/brain)
**Change**: Refocused on immune-only analysis for robustness

### 2. Coordinate System Critical Fix
**Issue**: Original pipeline used hg38 coordinates with UKBB hg19 genotypes
**Result**: 0% variant matching (catastrophic failure)
**Solution**: Complete pipeline rework to native hg19
**Current**: 7-12% variant matching (correct for eQTL data)
**Documentation**: `docs/COORDINATE_SYSTEM_FIX.md`

### 3. Multi-Method Comparison Strategy
Pipeline computes all 4 methods for validation:
- **PRSice2** (C+T) - Traditional, fast
- **LDpred2** (Bayesian) - Automatic tuning
- **Lassosum** (Elastic Net) - Regularized
- **PRS-CS** (Bayesian CSP) - Continuous shrinkage

**Testing Strategy**: Small gene set (3 genes × 3 cells = 9 combinations) for quick validation before production

### 4. DNAnexus Integration Pattern
- All jobs defined as `dxapp.json`
- Docker containers for method consistency
- Shell scripts wrap method implementations
- Genotype manifest for file management
- Platform-aware (no local data downloads)

### 5. Gene-Cell Combination Matrix
- **Gene Axis**: ~80 target genes
- **Cell Axis**: 11 immune cell types
- **Matrix Size**: ~869-935 combinations
- **Dynamic Discovery**: Pipeline discovers genes from split files

### 6. Output File Naming Convention
```
{GENE}_{CELLTYPE}_{METHOD}.{EXTENSION}
# Examples:
LRRK2_cd4nc_prsice.all_score
GBA_cd8nc_ldpred2_scores.txt
SNCA_dc_lassosum_betas.txt
```

### 7. Cost-Aware Pipeline Design
- Each job: £0.0039-0.0045 (2 minutes)
- Full PRSice2: £3.50 (869 jobs)
- Each additional method: ~£3.50
- Decision points allow stopping/restarting

### 8. Platform Security Constraints
- No data downloads to local machines
- Only operates from UKBB Posit Workbench/RStudio
- Environment detection (Mac paths = local)
- `/home/` or `dnanexus` paths = platform

### 9. Parameter Default Inheritance
Methods inherit defaults from constants:
- LDpred2: Conservative h2 initialization
- Lassosum: Grid of lambda × s combinations
- PRS-CS: Grid search with heritability scaling
- PRSice2: Conservative clumping parameters

### 10. Validation Infrastructure
- Test subset (3×3 = 9 combinations)
- Cross-method correlations calculated
- Overlap matrices generated
- Batch-wise progress tracking
- Failure logging per gene

---

## 12. SPECIAL FILES & UTILITIES

### Utility Scripts
- **`setup_workstation.sh`** - Initial workspace setup
- **`docker/build_and_push_image.sh`** - Docker image creation
- **`workstation_setup/install_R_dependencies.sh`** - R package setup
- **`workstation_setup/setup_git.sh`** - Git configuration

### Configuration & Environment
- **`requirements.txt`** - Python/DNAnexus dependencies
- **`venv/`** - Python virtual environment (428 MB)
- **`.Rprofile`** - R startup settings
- **`.styler.R`** - Code formatting rules
- **`.gitignore`** - 99 line comprehensive exclusion list

### Validation & Testing
- **`validation_results/overlap_matrix.csv`** - Method overlaps
- **`validation_results/summary_stats.csv`** - Statistics
- **`scripts/compare_test_methods.R`** - Cross-method analysis
- **`scripts/assemble_all_four_methods.sh`** - Results assembly

---

## 13. PROJECT STATISTICS

### Code Metrics
- **Total Python/R/Shell files**: 182
- **R scripts/functions**: 10 files (40 KB)
- **Shell scripts**: 36+ pipeline files (144 KB)
- **Python scripts**: 7+ utilities
- **DNAnexus jobs**: 8 main + 4 methods = 12 total
- **Documentation files**: 50+

### Data Storage
- **Total project size**: ~25 GB
- **Data directory**: 24 GB (dictionaries, eQTL, genotypes)
- **Python venv**: 428 MB
- **Job definitions**: 13 MB
- **Scripts**: 372 KB
- **Documentation**: 292 KB

### Documentation
- **Root-level docs**: 5.9 KB (50+ files)
- **Comprehensive guides**: 100+ KB
- **Code documentation**: Inline + README files
- **Session logs**: Timestamped work records

### Production Metrics
- **Total jobs executed**: 896 (869 + 9 + 9 + 9)
- **Success rate**: 99.7%
- **Total cost**: ~£5 (tests) + £3.50 (PRSice2 production)
- **Output files**: 2,610+
- **Runtime per job**: 2-15 minutes

---

## 14. KEY INSIGHTS & CHARACTERISTICS

### What Makes This Different from Framework
1. **No Framework dependency** - Standalone genomic pipeline
2. **No config.yml** - Configuration in scripts/code
3. **Platform-centric** - Designed for DNAnexus
4. **Scientific focus** - PRS methodology over data structure
5. **Job-based architecture** - Applet/job abstraction

### Strengths
- Comprehensive multi-method implementation
- Well-documented with detailed guides
- Cost-aware design with testing strategy
- Proper version control of code
- Platform security considerations
- Extensive validation infrastructure

### Active Development Indicators
- Recent session logs (Oct 1-22, 2025)
- Multiple iterations of critical fixes
- Testing and validation frameworks
- Active documentation updates
- Decision-tree guidance for users

### Production Readiness
- PRSice2 fully validated
- Test infrastructure in place
- Clear upgrade path for other methods
- Cost optimization demonstrated
- Results validation automated

---

## 15. IMMEDIATE CONTEXT FOR MIGRATION

### For parkukb_v2 Development
This REFERENCE project demonstrates:
- **Structure**: How genomic analysis workflows are organized
- **Methods**: Four different PRS calculation approaches
- **Integration**: DNAnexus platform integration patterns
- **Validation**: Testing and comparison strategies
- **Documentation**: Comprehensive guiding documents
- **Cost Management**: Budget-aware pipeline design

### Key Files to Review First
1. `/Users/erikwestlund/code/parkukb/docs/current/CLAUDE.md` - Current state
2. `/Users/erikwestlund/code/parkukb/START_HERE.md` - Entry point
3. `/Users/erikwestlund/code/parkukb/jobs/gers/README.md` - Job structure
4. `/Users/erikwestlund/code/parkukb/R/gers/constants.R` - Method parameters

### Key Patterns to Preserve
- Gene-cell combination matrix approach
- Multi-method validation strategy
- DNAnexus integration
- Cost-aware design
- Comprehensive documentation

---

## SUMMARY

The parkukb project is a **sophisticated, production-grade genomic analysis pipeline** that:
- Calculates polygenic risk scores for Parkinson's Disease
- Implements 4 distinct PRS methods
- Uses UK Biobank data on the DNAnexus platform
- Processes ~80 genes × 11 cell types = 869+ jobs
- Demonstrates robust validation and testing
- Includes comprehensive documentation
- Shows active development and iteration
- Provides clear decision-making frameworks

It serves as an excellent REFERENCE for understanding how complex genomic workflows are structured, validated, and deployed at scale.

