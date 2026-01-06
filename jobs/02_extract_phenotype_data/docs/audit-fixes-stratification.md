# Job 02 Stratification Consistency Fixes (v2.0.10 → v2.0.11)

## Date
2025-10-25

## Summary of Issues Found

During phenotype summary review, discovered systematic inconsistency in how case definitions were used for stratified analyses vs overall totals.

## Root Cause

The script computed **three different PD case definitions** but used them inconsistently:

1. **pd_status** (line 250): Combined ADO + self-reported PD
2. **pd_all_cause** (line 256): All-cause Parkinson's report only
3. **pd_ado_prevalent** (line 222): Algorithmically-defined prevalent only

**Problem**: Summary statistics reported `pd_all_cause` totals, but stratified analyses used `pd_status` for subsetting.

## Affected Code Sections

### Issue 1: Sex Stratification (v2.0.10 fix)
**File**: `resources/process_phenotypes.R`, lines 338-340

**Before**:
```r
# PD cases by sex
n_pd_male <- comprehensive_phenotypes[pd_status == 1 & sex == 1, .N]
n_pd_female <- comprehensive_phenotypes[pd_status == 1 & sex == 0, .N]
```

**After**:
```r
# PD cases by sex (using all-cause definition to match summary statistics)
n_pd_male <- comprehensive_phenotypes[pd_all_cause == 1 & sex == 1, .N]
n_pd_female <- comprehensive_phenotypes[pd_all_cause == 1 & sex == 0, .N]
```

**Impact**: Fixed 298-case discrepancy (4,869 all-cause vs 4,571 sex-stratified sum)

### Issue 2: Controls Count (v2.0.11 fix)
**File**: `resources/process_phenotypes.R`, line 328

**Before**:
```r
n_controls <- comprehensive_phenotypes[pd_status == 0, .N]
```

**After**:
```r
n_controls <- comprehensive_phenotypes[pd_all_cause == 0, .N]
```

**Impact**: Ensures control count matches complement of all-cause cases

### Issue 3: Age Stratification (v2.0.11 fix)
**File**: `resources/process_phenotypes.R`, lines 539-550

**Before**:
```r
age_controls <- comprehensive_phenotypes[pd_status == 0, mean(age_at_recruitment, na.rm = TRUE)]
age_cases <- comprehensive_phenotypes[pd_status == 1, mean(age_at_recruitment, na.rm = TRUE)]
# ... and in sprintf statements
comprehensive_phenotypes[pd_status == 0, sd(...)]
comprehensive_phenotypes[pd_status == 1, sd(...)]
```

**After**:
```r
age_controls <- comprehensive_phenotypes[pd_all_cause == 0, mean(age_at_recruitment, na.rm = TRUE)]
age_cases <- comprehensive_phenotypes[pd_all_cause == 1, mean(age_at_recruitment, na.rm = TRUE)]
# ... and in sprintf statements
comprehensive_phenotypes[pd_all_cause == 0, sd(...)]
comprehensive_phenotypes[pd_all_cause == 1, sd(...)]
```

**Impact**: Age stratification now matches case definition used in summary totals

## Case Definition Differences

The 298-case difference between definitions represents:

```
pd_all_cause cases: 4,869
pd_status cases: 4,571
Difference: 298 cases (6.1% of all-cause total)
```

These 298 cases are in the all-cause definition but not in the combined ADO + self-reported definition. This likely represents:
- Cases from additional data sources in all-cause
- Timing differences in case ascertainment
- Legitimate methodological variation

## What Was NOT Changed

### PLINK Phenotype Files (Intentionally)
The PLINK output files (`pd_phenotypes_plink.txt`) continue to use `pd_status` (line 697):

```r
plink_format <- comprehensive_phenotypes[, .(
  FID = eid,
  IID = eid,
  PD = pd_status  # Combined ADO + self-reported
)]
```

**Rationale**: `pd_status` is the primary outcome variable for downstream PRS analyses. This is scientifically appropriate and intentional.

### Data Profile Outcome Section (Intentionally)
Lines 451-459 report each definition separately with proper labels:
- pd_status (Prevalent PD)
- pd_incident (Incident PD)
- pd_all_cause

This is correct - showing all definitions for comparison.

## Covariate Completeness Assessment

While reviewing, assessed completeness of key covariates:

| Covariate | Completeness | Missing |
|-----------|--------------|---------|
| sex | 100.0% | 0 |
| age_at_recruitment | 100.0% | 0 |
| ethnic_background | 100.0% | 0 |
| smoking_status | 100.0% | 0 |
| **bmi** | **99.4%** | **3,103 (0.6%)** |

**Conclusion**: Only BMI has minor missingness (0.6%). This is acceptable and won't affect most analyses.

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.0.9 | 2025-10-25 | ROOT FIX: Add eid to field list |
| 2.0.10 | 2025-10-25 | Fix sex stratification case definition mismatch |
| 2.0.11 | 2025-10-25 | Fix age and control count stratification consistency |

## Testing Plan

### Pre-deployment Validation
- [x] Code changes reviewed
- [x] All stratification uses pd_all_cause consistently
- [x] PLINK files intentionally use pd_status (documented)
- [ ] v2.0.11 built on DNAnexus
- [ ] Test run completed successfully
- [ ] Summary statistics validated

### Expected Results (v2.0.11)

**Summary Statistics**:
```
Total_participants: 502,129
PD_cases_all_cause: 4,869
Controls: 497,260  (was 497,558 with pd_status)
```

**Sex Stratification** (should sum exactly):
```
PD_cases_male: ~2,900-3,100 (increased from 2,851)
PD_cases_female: ~1,750-1,950 (increased from 1,720)
Male + Female = 4,869 (exact match)
```

**Age Stratification**:
- Uses all-cause definition for both cases and controls
- Mean ages may shift slightly

### Validation Commands

```bash
# After job completes
dx cat /analysis_data/parkukb_v2/phenotypes_v2.0.11/pd_phenotypes_summary.txt

# Check that sex counts sum to total
# Check that controls + cases = total participants
```

## Scientific Impact

### Low Impact
- These were **reporting inconsistencies** only
- Underlying data and outcome variables were always correct
- Primary PLINK phenotype files unchanged (intentionally use pd_status)
- No downstream analyses affected

### Documentation Improved
- Case definitions now used consistently in stratified analyses
- Clear documentation of which definition is used where
- Explicit comments in code explaining choices

## Lessons Learned

1. **Define primary outcome clearly** at project start
2. **Use consistent definitions** throughout summary statistics
3. **Document multiple definitions** when they exist
4. **Add validation** that stratified analyses sum to totals
5. **Test summaries** as part of QC, not just data outputs

## References

- Initial bug report: phenotype-summary.html review (2025-10-25)
- UK Biobank field 31 (sex): 100% complete (501,938 participants)
- Related: docs/issues/v1-issues.md
