# Job 02 Version 2.0.10 - Sex Stratification Fix

## Date
2025-10-25

## Issue Identified
Sex-stratified PD case counts did not sum to total case count in summary statistics, creating a 298-case discrepancy.

## Root Cause Analysis

### The Bug
In `resources/process_phenotypes.R`:

**Line 339-340** calculated sex-stratified counts using `pd_status`:
```r
n_pd_male <- comprehensive_phenotypes[pd_status == 1 & sex == 1, .N]
n_pd_female <- comprehensive_phenotypes[pd_status == 1 & sex == 0, .N]
```

**Line 364** reported total using `n_pd_all_cause`:
```r
"PD_cases_all_cause",
n_pd_all_cause,
```

### Case Definition Mismatch

Three different PD case definitions exist in the script:

1. **pd_status** (line 250): `parkinsons_report_date` OR `self_reported_pd_date`
2. **pd_all_cause** (line 256): `all_cause_parkinsons_report_date` only
3. **n_pd_ado_prevalent** (line 222): Algorithmically-defined prevalent only

The sex counts used definition #1, but total used definition #2, creating the discrepancy:
- pd_status cases: 4,571 (2,851 male + 1,720 female)
- pd_all_cause cases: 4,869
- Difference: 298 cases

### Why This Happened
The all-cause definition captures additional cases not present in the combined ADO + self-reported definition. These 298 cases represent the difference between data sources.

## The Fix

### Code Change
File: `resources/process_phenotypes.R`, lines 338-340

**Before:**
```r
# PD cases by sex
n_pd_male <- comprehensive_phenotypes[pd_status == 1 & sex == 1, .N]
n_pd_female <- comprehensive_phenotypes[pd_status == 1 & sex == 0, .N]
```

**After:**
```r
# PD cases by sex (using all-cause definition to match summary statistics)
n_pd_male <- comprehensive_phenotypes[pd_all_cause == 1 & sex == 1, .N]
n_pd_female <- comprehensive_phenotypes[pd_all_cause == 1 & sex == 0, .N]
```

### Version Update
- Updated `dxapp.json` version: 2.0.9 → 2.0.10
- Updated whatsNew message to document fix

## Validation

### Pre-Fix Output (v2.0.9)
```
Total_participants: 502,129
PD_cases_all_cause: 4,869
PD_cases_male: 2,851
PD_cases_female: 1,720
Male + Female = 4,571 (298 cases missing)
```

### Expected Post-Fix Output (v2.0.10)
```
Total_participants: 502,129
PD_cases_all_cause: 4,869
PD_cases_male: [should be higher]
PD_cases_female: [should be higher]
Male + Female = 4,869 (exact match)
```

## Data Quality Considerations

### UK Biobank Sex Field Completeness
UK Biobank Field 31 (sex) is essentially complete:
- Total participants with sex data: 501,938
- Field stability: Complete
- Missing sex data is NOT the cause of this discrepancy

### Case Definition Differences
The 298-case difference represents legitimate variation between case definitions:
- All-cause definition is more inclusive
- May include cases from additional data sources
- Both definitions are scientifically valid for different purposes

## Impact Assessment

### Affected Outputs
- `pd_phenotypes_summary.txt` - Sex-stratified counts will change
- `pd_phenotypes_data_profile.txt` - Stratified analysis section updated
- Notebook: `notebooks/phenotype_summary/phenotype-summary.html`

### Not Affected
- Actual phenotype data files (CSV, PLINK format)
- Individual-level outcome variables
- Downstream PRS calculations
- Scientific validity of analyses

### Severity
**Low-Medium**: This was a reporting inconsistency only. The underlying data and outcome variables were correct. Only summary statistics were affected.

## Deployment Plan

### Next Steps
1. Build v2.0.10 applet on DNAnexus
2. Run test extraction to validate fix
3. Compare summary statistics with v2.0.9 output
4. Verify male + female counts sum to all-cause total
5. Update production phenotypes if needed

### Deployment Commands
```bash
cd /Users/erikwestlund/code/parkukb_v2
./scripts/deploy-job-02.sh

# After successful build:
dx run /jobs/parkukb_v2_extract_phenotypes \
    -idataset_id="your-dataset-id" \
    --destination=/test_outputs/v2.0.10/ \
    --name="test_phenotype_extraction_v2.0.10" \
    --yes
```

### Validation Checklist
- [ ] Sex counts sum to total all-cause cases
- [ ] Male:Female ratio remains biologically plausible (~2:1)
- [ ] Total case count unchanged from v2.0.9
- [ ] Data profile shows consistent stratification

## Lessons Learned

1. **Always use consistent case definitions** across summary statistics
2. **Document multiple case definitions** clearly when they exist
3. **Add validation checks** to ensure counts sum correctly
4. **Test summary statistics** as part of QC process

## References

- Issue identified: 2025-10-25 during phenotype summary notebook review
- Fixed in commit: [to be added]
- UK Biobank Field 31 documentation: https://biobank.ndph.ox.ac.uk/showcase/field.cgi?id=31
- Related: `docs/issues/v1-issues.md` for other v1 bugs addressed
