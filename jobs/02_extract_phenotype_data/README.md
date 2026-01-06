# Job 02: Extract Phenotype Data

Extracts and processes Parkinson's Disease phenotype data from UK Biobank for the GERS pipeline.

## Overview

This job uses the UK Biobank `table-exporter` app to extract participant-level data and processes it into multiple format-specific outputs for downstream PRS analyses.

## Inputs

| Name | Type | Required | Description |
|------|------|----------|-------------|
| `dataset_id` | string | Yes | UK Biobank dataset or cohort ID (e.g., `project-xxx:dataset-yyy`) |
| `output_prefix` | string | No | Output file prefix (default: `pd_phenotypes`) |
| `field_list_file` | file | No | Custom UK Biobank field list to extract |

## Outputs

| Name | Description |
|------|-------------|
| `comprehensive_phenotypes` | Main CSV with all phenotypes, outcomes, and covariates |
| `plink_phenotype` | PLINK-formatted file (FID, IID, PD) for PRS calculations |
| `plink_phenotype_incident` | PLINK format with only incident cases (diagnosed post-enrollment) |
| `covariates_file` | Tab-separated covariates (age, sex, BMI, smoking, ethnicity) |
| `summary_statistics` | Summary of case counts and demographics |
| `field_manifest` | List of UK Biobank fields extracted |

## Phenotype Definitions

### Primary Outcomes

1. **PD Status** (`pd_status`)
   - Binary indicator: 1 = PD case, 0 = control
   - Based on algorithmically-defined outcomes (ADO)
   - Defined by non-missing `parkinsons_report_date`

2. **Incident PD** (`pd_incident`)
   - PD diagnosed after enrollment (`parkinsons_report_date >= first_assessment_date`)
   - Preferred for PRS analyses (avoids reverse causation)

3. **Prevalent PD** (`pd_prevalent`)
   - Any PD diagnosis regardless of timing
   - Includes pre-existing cases at enrollment

4. **All-Cause PD** (`pd_all_cause`)
   - Broader definition including secondary parkinsonism
   - Based on `all_cause_parkinsons_report_date`

### Covariates

**Demographics:**
- Age at recruitment
- Sex (0 = female, 1 = male)
- Ethnicity (UK Biobank categories)

**Lifestyle:**
- BMI
- Smoking status
- Alcohol intake frequency
- Coffee consumption

**Biomarkers** (always included):
- Cholesterol (total, HDL, LDL)
- HbA1c
- Triglycerides
- Urate
- Vitamin D
- Testosterone/SHBG

## UK Biobank Fields Extracted

Standard field list includes ~45 fields:

**Core Demographics:**
- `p31` - Sex
- `p34`, `p52` - Year and month of birth
- `p21003_i0` - Age at recruitment
- `p200`, `p21000_i0` - Ethnicity

**PD Outcomes:**
- `p42030`, `p42031` - PD report source and date
- `p42032`, `p42033` - All-cause PD source and date

**Health Measures:**
- `p21001_i0` - BMI
- `p20116_i0` - Smoking status
- `p1558_i0` - Alcohol intake
- `p1498_i0` - Coffee intake

**Biomarkers:**
- `p30690_i0` - Cholesterol
- `p30750_i0` - HbA1c
- `p30760_i0` - HDL cholesterol
- `p30780_i0` - LDL direct
- `p30870_i0` - Triglycerides
- `p30880_i0` - Urate
- `p30890_i0` - Vitamin D

See `field_names.txt` in job resources for complete list.

## Running the Job

### On DNAnexus Platform

```bash
# Basic run with dataset ID
dx run parkukb_v2_extract_phenotypes \
  -idataset_id="project-xxx:dataset-yyy" \
  --destination=/outputs/phenotypes/

# Custom output prefix
dx run parkukb_v2_extract_phenotypes \
  -idataset_id="project-xxx:dataset-yyy" \
  -ioutput_prefix="pd_cohort_2025" \
  --destination=/outputs/phenotypes/
```

### Local Testing (R script only)

```r
# Test R processing script locally with sample data
Rscript resources/process_phenotypes.R \
  --input sample_data.csv \
  --output-prefix test_phenotypes \
  \
  --output-dir test_output/
```

## Expected Outputs

For a typical UK Biobank cohort (~500,000 participants):

**File Sizes:**
- Comprehensive CSV: ~100-150 MB
- PLINK files: ~15-20 MB each
- Covariates: ~20 MB
- Summary: <1 KB

**Processing Time:**
- Table extraction: 5-15 minutes
- R processing: 2-5 minutes
- Total: ~10-20 minutes

**Case Counts (approximate):**
- Total participants: ~500,000
- PD cases (prevalent): ~2,500-3,000 (0.5-0.6%)
- PD cases (incident): ~1,500-2,000 (0.3-0.4%)
- Controls: ~497,000

## Output File Formats

### 1. Comprehensive Phenotypes (`*_phenotypes.csv`)

CSV with all phenotypes and covariates:
```
eid,pd_status,pd_incident,pd_prevalent,sex,age_at_recruitment,bmi,...
1000001,0,0,0,1,55,27.3,...
1000002,1,1,1,0,62,24.1,...
```

### 2. PLINK Phenotype (`*_plink.txt`)

Tab-separated PLINK format:
```
FID    IID    PD
1000001    1000001    0
1000002    1000002    1
```

### 3. Covariates (`*_covariates.txt`)

Tab-separated covariates for adjusted analyses:
```
FID    IID    AGE    SEX    BMI    ETHNIC    SMOKING
1000001    1000001    55    1    27.3    1    2
```

### 4. Summary Statistics (`*_summary.txt`)

Tab-separated summary metrics:
```
Metric    Value
Total_participants    500000
PD_cases_prevalent    2847
PD_cases_incident    1792
Percent_prevalent    0.57
Mean_age_at_recruitment    56.5
```

## Validation and QC

The job performs automatic validation:

1. **File existence checks** - All expected outputs created
2. **Row count consistency** - Same N across all files
3. **Missing data checks** - Key columns not all NA
4. **Case count validation** - PD cases within expected range
5. **Date logic** - Incident cases properly identified

Review `summary_statistics` output for QC metrics.

## Downstream Usage

**Next Jobs:**
- Job 03: Curate target manifests
- Job 04: Extract SNP genotypes
- Jobs 06-09: PRS calculations (PRSice2, LDpred2, Lassosum, PRS-CS)

**File Usage:**
- Use `*_plink.txt` as phenotype input for PRS jobs
- Use `*_incident_plink.txt` for incident-only analyses
- Use `*_covariates.txt` for adjusted PRS models

## Known Issues from v1

**Fixed in v2:**
- ✓ Better handling of missing dates
- ✓ Explicit incident vs prevalent definitions
- ✓ Comprehensive field manifest
- ✓ Validation checks built into pipeline
- ✓ Framework integration for reproducibility

## Files in This Job

```
02_extract_phenotype_data/
├── dxapp.json                      # DNAnexus app specification
├── src/
│   └── extract_phenotypes.sh       # Main shell script
├── resources/
│   └── process_phenotypes.R        # R processing script
├── README.md                       # This file
├── science.md                      # Scientific background
├── software.md                     # Technical documentation
├── acceptance-criteria.md          # Success criteria
├── todo.md                         # Task tracking
└── issues.md                       # Known issues
```

## Container Requirements

This job uses the `parkukb-analysis:1.0.0` Docker container which includes:
- R 4.4.1
- data.table, dplyr, tidyr, readr, lubridate, stringr
- optparse, jsonlite

See `/docker/README.md` for container details.

## Resources

**Instance Type:** `mem1_ssd1_v2_x16`
- 16 cores, 32 GB RAM
- ~10-20 minutes runtime
- ~£0.20 per run

**Timeout:** 3 hours (generous buffer)

## Support

For issues or questions:
1. Review job logs on DNAnexus platform
2. Check `summary_statistics` output for QC failures
3. Consult main project documentation at `/docs/`

## Version History

- **v2.0.0** (2025-01-22): Complete rewrite with Framework integration
  - Improved phenotype definitions
  - Better validation and QC
  - Comprehensive output formats
  - Integrated with Docker container

- **v1.0.0** (2024): Original implementation
  - Basic phenotype extraction
  - Limited validation
  - Hardcoded field lists
