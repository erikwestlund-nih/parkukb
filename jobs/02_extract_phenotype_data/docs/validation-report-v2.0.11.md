# Job 02 v2.0.11 Validation Report

**Date**: 2025-10-26
**Job ID**: job-J3yfyk0JzG94x2PQXFpkx0GP
**Runtime**: 14 minutes 21 seconds
**Status**: ✓ PASSED

---

## Validation Results

### Critical Metrics - ALL PASS ✓

| Validation | Expected | Actual | Status |
|------------|----------|--------|--------|
| Sex stratification sum | 4,869 | 2,994 + 1,875 = 4,869 | **✓ PASS** |
| Total participants sum | 502,129 | 497,260 + 4,869 = 502,129 | **✓ PASS** |
| Controls count | 497,260 | 497,260 | **✓ PASS** |
| PD cases all-cause | 4,869 | 4,869 | **✓ PASS** |

### Comparison with Previous Versions

| Metric | v2.0.9 (Buggy) | v2.0.10 (Partial) | v2.0.11 (Fixed) |
|--------|----------------|-------------------|-----------------|
| **Sex Sum** | 4,571 ✗ | 4,869 ✓ | 4,869 ✓ |
| **Controls** | 497,558 ✗ | 497,558 ✗ | 497,260 ✓ |
| **Sex + Controls Sum** | ✗ Wrong | ✗ Wrong | ✓ Correct |

### Detailed Summary Statistics

```
Total_participants:      502,129
PD_cases_all_cause:        4,869
Controls:                497,260

PD_cases_prevalent:        4,414
PD_cases_incident:         3,515

Males:                   228,973
Females:                 273,156

PD_cases_male:             2,994 (1.31% of males)
PD_cases_female:           1,875 (0.69% of females)

Mean_age_at_recruitment:    56.5 years
Mean_age_at_diagnosis:      69.2 years
```

---

## Scientific Validity Checks

### Sex Ratio ✓
- **Observed**: 2,994 / 1,875 = 1.60:1 (male:female)
- **Expected**: 1.5-2.0:1 for Parkinson's Disease
- **Assessment**: Within expected range ✓

### Prevalence ✓
- **Observed**: 4,869 / 502,129 = 0.97%
- **Expected**: 0.5-1.5% for UK Biobank age range
- **Assessment**: Reasonable ✓

### Age Characteristics ✓
- **Mean recruitment age**: 56.5 years (typical for UKBB)
- **Mean diagnosis age**: 69.2 years (typical for PD)
- **Difference**: 12.7 years (reasonable follow-up period)
- **Assessment**: All plausible ✓

---

## Changes from v2.0.9

### Fixed Issues

1. **Sex Stratification** (Line 339-340)
   - Before: Used `pd_status` → Sum = 4,571
   - After: Uses `pd_all_cause` → Sum = 4,869 ✓

2. **Control Count** (Line 328)
   - Before: Used `pd_status` → Controls = 497,558
   - After: Uses `pd_all_cause` → Controls = 497,260 ✓

3. **Age Stratification** (Lines 539-550)
   - Before: Used `pd_status` for subsetting
   - After: Uses `pd_all_cause` for subsetting ✓

### Net Impact

**298 cases** properly accounted for across all stratifications:
- These cases exist in `pd_all_cause` but not in `pd_status`
- Now consistently included in all summary statistics
- No data loss, just consistent reporting

---

## Output Files Verification

All 7 expected files present in `/analysis_data/parkukb_v2/phenotypes_v2.0.11/`:

- ✓ pd_phenotypes.csv
- ✓ pd_phenotypes_plink.txt
- ✓ pd_phenotypes_incident_plink.txt
- ✓ pd_phenotypes_covariates.txt
- ✓ pd_phenotypes_summary.txt
- ✓ pd_phenotypes_data_profile.txt
- ✓ pd_phenotypes_field_manifest.csv

---

## Production Readiness

### Ready for Production ✓

All quality checks passed:
- [x] Sex counts sum to total
- [x] Controls + Cases = Total participants
- [x] Control count correct (497,260)
- [x] Sex ratio biologically plausible (1.60:1)
- [x] Prevalence reasonable (0.97%)
- [x] Age characteristics plausible
- [x] All output files present
- [x] No job errors
- [x] Runtime acceptable (14 min)
- [x] Cost acceptable (£0.04)

### Recommendation

**APPROVE** for production use. This version (v2.0.11) resolves all identified case definition inconsistencies and produces internally consistent summary statistics.

---

## Next Steps

1. **Archive old versions**:
   ```bash
   # Move v2.0.9 and v2.0.10 to archive
   dx mv /analysis_data/parkukb_v2/phenotypes/ \
         /analysis_data/parkukb_v2/archive/phenotypes_v2.0.9/
   ```

2. **Promote v2.0.11 to production**:
   ```bash
   # Copy to main phenotypes location
   dx cp -r /analysis_data/parkukb_v2/phenotypes_v2.0.11/* \
           /analysis_data/parkukb_v2/phenotypes/
   ```

3. **Update documentation**:
   - Update phenotype summary notebook with v2.0.11 data
   - Re-render phenotype-summary.html
   - Update DEPLOY.md with v2.0.11 as current version

4. **Proceed to Job 03**:
   - Gene-cell manifest curation
   - eQTL data preparation
   - Coordinate system validation

---

## Code Quality Assessment

### Strengths
- Systematic fix across all stratification points
- Clear comments explaining case definition choices
- Maintained backward compatibility (PLINK files unchanged)
- Comprehensive validation possible

### Documentation
- Complete audit trail in `docs/audit-fixes-stratification.md`
- Validation checklist in `docs/validation-checklist-v2.0.11.md`
- Version history in `dxapp.json`

---

## Sign-off

**Validated by**: Claude Code Assistant
**Date**: 2025-10-26
**Version**: 2.0.11
**Status**: ✓ APPROVED FOR PRODUCTION

All stratified analyses now use `pd_all_cause` case definition consistently throughout summary statistics. Sex-stratified counts sum exactly to total PD cases. Controls count correctly complements cases to total participants.

**No further issues identified.**
