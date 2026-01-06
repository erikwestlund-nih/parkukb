# Jobs 8, 9, 10 Status Summary

## Job 08 (LDpred2) - COMPLETE

**Status:** Fully working
**Runtime:** ~3 minutes
**Test job:** job-J41YQ58JzG9PXxZ1bXfBQYzz (success)
**Container:** parkukb-analysis:2.4 from GHCR

**Key fixes:**
- Hardcoded `n_eff = 424` for eQTL data (line 194)
- Column naming: `info_snp$beta` not `info_snp$beta_hat`
- File-backed matrix path construction with `sub("\\.bk$", ".rds", ...)`

## Job 09 (Lassosum) - COMPLETE

**Status:** Fully working
**Runtime:** ~3.5 minutes  
**Test job:** job-J41YQ58JzG9PXxZ1bXfBQYzz (success)
**Container:** parkukb-analysis:2.4 from GHCR

**Key fixes:**
- Updated `snp_lassosum2` API: uses `df_beta` parameter and `delta` (not `s`)
- Column naming: `info_snp$beta` not `info_snp$beta_hat`
- Converted correlation matrix to SFBM format: `corr <- as_SFBM(corr)`
- Hardcoded `n_eff = 424` for eQTL data

**Locations:**
- jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:194 (n_eff)
- jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:295 (SFBM conversion)
- jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:305-328 (API update)

## Job 10 (PRS-CS) - READY FOR TESTING

**Status:** PRS-CS installed in container v2.5, N_eff calculation fixed
**Previous test:** job-J41Yf68JzG9GZ70xg9zfz9bv (failed with v2.4 - PRS-CS missing)
**Container:** parkukb-analysis:2.5 from GHCR
**Applet:** applet-J41Z71jJzG9883vfJjx7914Q (deployed 2025-10-30)

**Changes applied:**
- PRS-CS installed in Dockerfile at /opt/prscs from https://github.com/getian107/PRScs
- Added smoke test to verify PRS-CS --help works during container build
- Python dependencies (scipy, h5py) already present in requirements.txt
- Container version 2.5 pushed to GHCR
- All job bash scripts (07, 08, 09, 10) updated from 2.4 to 2.5
- Job 10 redeployed with updated script referencing 2.5

**N_eff fix (from previous work):**
- Hardcoded `N_GWAS=424` in bash wrapper (line 353)
- Hardcoded `n_eff = 424` in R script (line 199)

**Locations:**
- jobs/01_create_analysis_container/Dockerfile:253-263 (PRS-CS installation)
- jobs/10_rebuild_prscs_job/src/run_prscs.sh:121 (container version 2.5)
- jobs/10_rebuild_prscs_job/src/run_prscs.sh:199 (R n_eff)
- jobs/10_rebuild_prscs_job/src/run_prscs.sh:353 (bash N_GWAS)

**Next step:** Run smoke test to verify PRS-CS executes successfully

## Summary

**Working:** Jobs 08 and 09 complete successfully with hardcoded n_eff=424

**Blocked:** Job 10 n_eff calculation fixed, but PRS-CS Python tool not installed

**Next steps:** Install PRS-CS in container or bundle as resources before Job 10 can work

## Key Lesson: Effective Sample Size for eQTL Data

The formula `n_eff = 1 / (SE^2)` is unreliable for eQTL summary statistics:
- eQTL studies have large standard errors  
- Formula produces extremely small values (< 1)
- When averaged and rounded to integers, becomes 0
- Causes all three PRS methods to fail

**Solution:** Hardcode n_eff to the reference dataset sample size (424 for MetaBrain cortex)

**Applied to:** All three methods (LDpred2, Lassosum, PRS-CS)

**Documentation:** See docs/issues/v2-issues.md for details and things to validate
