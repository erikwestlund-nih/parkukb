# Job 02 v2.0.11 Validation Checklist

## Expected Results

### Summary Statistics Validation

| Metric | Expected Value | Calculation | Status |
|--------|---------------|-------------|--------|
| Total_participants | 502,129 | - | |
| PD_cases_all_cause | 4,869 | - | |
| Controls | **497,260** | 502,129 - 4,869 | |
| PD_cases_male | ~2,994 | (from pd_all_cause) | |
| PD_cases_female | ~1,875 | (from pd_all_cause) | |
| **Male + Female Sum** | **4,869** | Must equal PD_cases_all_cause | |
| **Cases + Controls** | **502,129** | Must equal Total_participants | |

### Validation Commands

```bash
# 1. Check summary statistics
dx cat /analysis_data/parkukb_v2/phenotypes_v2.0.11/pd_phenotypes_summary.txt

# 2. Verify sex stratification
# Male + Female should equal PD_cases_all_cause exactly
awk -F'\t' '$1=="PD_cases_male" || $1=="PD_cases_female" || $1=="PD_cases_all_cause" {print}' \
    /path/to/summary.txt

# 3. Verify total counts
# Controls + PD_cases_all_cause should equal Total_participants
awk -F'\t' '$1=="Total_participants" || $1=="Controls" || $1=="PD_cases_all_cause" {print}' \
    /path/to/summary.txt

# 4. Check data profile age stratification
dx cat /analysis_data/parkukb_v2/phenotypes_v2.0.11/pd_phenotypes_data_profile.txt | \
    grep -A 10 "Age at Recruitment by PD Status"
```

## Changes from v2.0.9

| Component | v2.0.9 | v2.0.11 | Fix |
|-----------|--------|---------|-----|
| Sex stratification | pd_status | pd_all_cause | ✓ |
| Control count | pd_status | pd_all_cause | ✓ |
| Age stratification | pd_status | pd_all_cause | ✓ |
| Male + Female sum | 4,571 | 4,869 | ✓ |
| Controls count | 497,558 | 497,260 | ✓ |

## v2.0.10 vs v2.0.11 Differences

| Metric | v2.0.10 | v2.0.11 | Change |
|--------|---------|---------|--------|
| Sex stratification | ✓ Fixed | ✓ Fixed | Same |
| Control count | ✗ 497,558 | ✓ 497,260 | **Fixed** |
| Age stratification | ? Unknown | ✓ Fixed | **Fixed** |

## Data Profile Checks

### Section 5: Stratified Analysis

**PD Cases by Sex** should show:
```
Male PD cases: 2,994 (X.XX% of males)
Female PD cases: 1,875 (X.XX% of females)
Male:Female ratio among cases: ~1.60:1
```

**Age at Recruitment by PD Status** should use pd_all_cause definition:
```
Controls: Mean ~56.X years (SD: ~X.X)
PD Cases: Mean ~XX.X years (SD: ~X.X)
```

## File Outputs Check

All 7 files should be present:
- [ ] pd_phenotypes.csv
- [ ] pd_phenotypes_plink.txt (uses pd_status - intentional)
- [ ] pd_phenotypes_incident_plink.txt
- [ ] pd_phenotypes_covariates.txt
- [ ] pd_phenotypes_summary.txt
- [ ] pd_phenotypes_data_profile.txt
- [ ] pd_phenotypes_field_manifest.csv

## Scientific Validity Checks

### Sex Ratio
- Expected male:female ratio ~1.5-2.0:1 (PD is more common in males)
- Observed: 2,994/1,875 = 1.60:1 ✓

### Prevalence
- Total PD prevalence: 4,869/502,129 = 0.97% ✓
- This is reasonable for UK Biobank age range (40-70 at baseline)

### Age Characteristics
- Mean age at recruitment should be ~55-60 years ✓
- Mean age at PD diagnosis should be ~65-75 years ✓
- Difference ~10-15 years represents follow-up time ✓

## Known Intentional Differences

### PLINK Files Use pd_status
The PLINK phenotype files intentionally use `pd_status` (combined ADO + self-reported):
```r
# Line 697 in process_phenotypes.R
PD = pd_status  # This is correct and intentional
```

**Why**: `pd_status` is the primary outcome for PRS analyses. It combines the most reliable sources and excludes some edge cases in all-cause definition.

### Multiple Case Definitions in Data Profile
The data profile correctly reports multiple definitions:
- pd_status (Prevalent PD)
- pd_incident (Incident PD)
- pd_all_cause

This is intentional for transparency and allows users to choose appropriate definition.

## Regression Tests

Compare with v2.0.9 output to ensure only intended changes:

| File | Should Change | Actual |
|------|--------------|--------|
| Comprehensive CSV | No | |
| PLINK files | No | |
| Covariates | No | |
| Summary stats | Yes (Controls, stratification) | |
| Data profile | Yes (Section 5 only) | |

## Sign-off

- [ ] Sex counts sum to total (4,869)
- [ ] Controls + Cases = Total (502,129)
- [ ] Control count = 497,260
- [ ] Male:Female ratio biologically plausible
- [ ] Age stratification uses pd_all_cause
- [ ] All 7 output files present
- [ ] No errors in job log
- [ ] Data profile Section 5 updated
- [ ] PLINK files unchanged (intentional)

## Approval

**Validated by**: ___________________
**Date**: ___________________
**Notes**: ___________________

## Next Steps After Validation

1. Copy v2.0.11 outputs to production location
2. Update phenotype summary notebook
3. Re-render phenotype-summary.html
4. Archive v2.0.9 and v2.0.10 outputs
5. Proceed to Job 03 (gene-cell manifest curation)
