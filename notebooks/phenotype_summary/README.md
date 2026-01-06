# UK Biobank Parkinson's Disease Phenotype Summary

This directory contains aggregate-level summary statistics and visualizations for the phenotype data extracted from UK Biobank (Job 02 v2.0.9).

## Files

- **phenotype-summary.html** (62KB) - Rendered HTML report with visualizations (OPEN THIS FILE)
- **phenotype-summary.qmd** - Source Quarto notebook
- **phenotype_summary.txt** - Raw summary statistics from Job 02
- **data_profile_header.txt** - Data profile header excerpt
- **README.md** - This file

## Contents

The HTML report includes:

1. **Cohort Composition**: Bar chart showing 502,129 total participants
   - Controls: 497,558 (99.1%)
   - Prevalent PD: 4,414 (0.88%)
   - Incident PD: 3,515 (0.70%)

2. **Sex Distribution**: Comparison of total cohort vs. PD cases by sex
   - Males: 228,973 total / 2,851 PD cases
   - Females: 273,156 total / 1,720 PD cases
   - Male:Female odds ratio: 1.66

3. **Age Characteristics**:
   - Mean age at recruitment: 56.5 years
   - Mean age at PD diagnosis: 69.2 years

4. **Data Quality Metrics**: Validation status and data provenance

## Data Source

- **Job**: job-J3yQg18JzG97j5pz3x32Y7Z9
- **Version**: Job 02 v2.0.9
- **Date**: October 25, 2025
- **Location**: `/analysis_data/parkukb_v2/phenotypes/`

## PHI Compliance

This report contains **ONLY aggregate-level statistics**. No individual participant data or Protected Health Information (PHI) is displayed. This report is safe to share and complies with UK Biobank data access policies.

## Viewing the Report

Open `phenotype-summary.html` in any web browser to view the full report with interactive visualizations.

## Regenerating the Report

To regenerate with updated data:

1. Download new summary statistics from DNAnexus:
   ```bash
   dx cat <job-id>:summary_statistics > phenotype_summary.txt
   dx cat <job-id>:data_profile | head -50 > data_profile_header.txt
   ```

2. Update the job ID in the notebook metadata (phenotype-summary.qmd)

3. Render the notebook:
   ```bash
   quarto render phenotype-summary.qmd
   ```
