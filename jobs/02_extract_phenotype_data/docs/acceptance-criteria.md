# Acceptance Criteria

## Core Requirements

1. Re-runnable DNAnexus job that logs all parameters, source files, and outputs
2. Automated extraction from UK Biobank using table-exporter
3. Multiple output formats for different downstream analyses
4. Comprehensive QC and data profiling

## Required Outputs

### 1. Comprehensive Phenotype File
- File: `{prefix}.csv`
- Contains: All phenotypes, outcomes, covariates, and demographics
- Format: CSV with descriptive column names
- Schema: Documented in data profile

### 2. PLINK Format Files
- File: `{prefix}_plink.txt`
  - Format: FID, IID, PD (prevalent cases)
  - For: Primary PRS calculations
- File: `{prefix}_incident_plink.txt`
  - Format: FID, IID, PD (incident cases only)
  - For: Sensitivity analyses excluding prevalent cases

### 3. Covariates File
- File: `{prefix}_covariates.txt`
- Format: Tab-separated with FID, IID, AGE, SEX, BMI, ETHNIC, SMOKING
- For: Adjusted association analyses

### 4. Summary Statistics
- File: `{prefix}_summary.txt`
- Contains:
  - Total participant count
  - Case counts by definition (prevalent, incident, all-cause)
  - Control counts
  - Sex distribution overall and by case status
  - Mean age at recruitment and diagnosis
  - Processing metadata (date, version)

### 5. Comprehensive Data Profile (NEW in v2)
- File: `{prefix}_data_profile.txt`
- Contains 8 sections:
  1. Dataset dimensions and overview
  2. Complete column inventory with data types and missingness
  3. PD outcome variable distributions
  4. Demographic characteristics with descriptive statistics
  5. Stratified analyses (PD by sex, age comparisons)
  6. Biomarker covariate summaries (if included)
  7. Data quality assessment by variable category
  8. Output file summary
- Purpose: Provides comprehensive view of data without downloading sensitive files

### 6. Field Manifest
- File: `{prefix}_field_manifest.csv`
- Contains: List of UK Biobank field IDs extracted
- Purpose: Documents exact data provenance

## Quality Checks

1. All output files must be present and non-empty
2. Case counts must be consistent across output files
3. No missing values in required identifier columns (FID, IID)
4. Date filtering logic must be documented and verifiable
5. Column completeness must be reported for all variables
6. Biomarker inclusion/exclusion must be parameterized

## Documentation Requirements

1. Job metadata logs all input parameters
2. Data provenance clearly documented (dataset ID, field list)
3. Processing timestamp and version recorded
4. Field definitions mapped to UK Biobank documentation
5. Case/control definitions explicitly stated

## Success Criteria

- Job completes successfully on DNAnexus RAP
- All 6 output files generated
- Data profile provides sufficient detail for QC without data download
- Summary statistics match expected UKBB cohort characteristics
- Extraction is reproducible with documented parameters

