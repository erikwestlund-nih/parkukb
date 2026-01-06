# Jobs 8, 9, 10 - All Fixes Applied

## Date: 2025-10-29

## Problem Summary

Jobs 08 (LDpred2), 09 (Lassosum), and 10 (PRS-CS) were completely non-functional, crashing immediately during smoke tests.

## Root Causes Identified

### 1. Bash Array Crash (Critical)
**Symptom:** All jobs crashed immediately after downloading inputs, with no error messages in logs.

**Root Cause:** Optional input `ld_reference_files` directory was not being created when no LD reference files were provided. The bash line:
```bash
LD_REF_LIST=($(find /home/dnanexus/in/ld_reference_files -type f 2>/dev/null | sort))
```
was causing a silent crash in the DNAnexus bash environment.

### 2. bigsnpr API Version Mismatch (Critical)
**Symptom:** After fixing bash crash, jobs failed with R errors like "unused argument" or "subscript out of bounds".

**Root Cause:** R scripts were written for a newer bigsnpr API, but Docker container has bigsnpr 1.12.15 (older version) with different function signatures.

## All Fixes Applied

### Fix 1: Safe LD Reference File Discovery
Applied to all three jobs (08, 09, 10).

**Before:**
```bash
LD_REF_LIST=($(find /home/dnanexus/in/ld_reference_files -type f 2>/dev/null | sort))
```

**After:**
```bash
LD_REF_LIST=()
if [ -d "/home/dnanexus/in/ld_reference_files" ]; then
    LD_REF_LIST=($(find /home/dnanexus/in/ld_reference_files -type f | sort))
fi
```

**Files Modified:**
- jobs/08_rebuild_ldpred2_job/src/run_ldpred2.sh:38-41
- jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:38-41
- jobs/10_rebuild_prscs_job/src/run_prscs.sh:37-40

### Fix 2: snp_fastImputeSimple API Correction
Applied to Jobs 08 and 09.

**Before:**
```r
snp_fastImputeSimple(G, ind.col = ind_keep, ncores = n_threads)
```

**After:**
```r
G <- snp_fastImputeSimple(G, method = "mode", ncores = n_threads)
```

**Rationale:** bigsnpr 1.12.15's `snp_fastImputeSimple()` only accepts `Gna`, `method`, and `ncores` parameters. No column subsetting supported.

**Files Modified:**
- jobs/08_rebuild_ldpred2_job/src/run_ldpred2.sh:278
- jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:284

### Fix 3: snp_ldpred2_auto API Correction
Applied to Job 08.

**Before:**
```r
ldpred_auto <- snp_ldpred2_auto(
  corr,
  info_snp = info_snp,
  allow_jump_sign = TRUE,
  burn_in = 500,
  num_iter = 1000,
  sparse = FALSE
)
```

**After:**
```r
df_beta <- data.frame(
  beta = info_snp$beta,
  beta_se = info_snp$beta_se,
  n_eff = info_snp$n_eff
)

ldpred_auto <- snp_ldpred2_auto(
  corr,
  df_beta = df_beta,
  h2_init = 0.5,
  allow_jump_sign = TRUE,
  burn_in = 500,
  num_iter = 1000,
  sparse = FALSE
)
```

**Rationale:** bigsnpr 1.12.15's `snp_ldpred2_auto()` uses `df_beta` parameter instead of `info_snp`, and requires `h2_init` (heritability initialization).

**Files Modified:**
- jobs/08_rebuild_ldpred2_job/src/run_ldpred2.sh:287-302

### Fix 4: big_counts Array Indexing
Applied to Job 09.

**Before:**
```r
counts_before <- big_counts(G, ind.col = ind_keep)
missing_entries_before <- sum(counts_before["nb_NA", ])
missing_variants_before <- sum(counts_before["nb_NA", ] > 0)
```

**After:**
```r
counts_before <- big_counts(G, ind.col = ind_keep)
missing_entries_before <- sum(counts_before[4, ])
missing_variants_before <- sum(counts_before[4, ] > 0)
```

**Rationale:** `big_counts()` returns a matrix with numeric indices for genotype values (0, 1, 2, NA). The NA count is in row 4, not a named row "nb_NA".

**Files Modified:**
- jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:280-288

### Fix 5: NaN Parameter Handling (Applied Earlier)
Applied to Job 09 submission script.

**Before:**
```r
"-ieffective_sample_size={ifelse(is.na(opt$`effective-sample`), 'NaN', opt$`effective-sample`)}"
```

**After:**
```r
eff_sample_param <- if (is.na(opt$`effective-sample`)) {
  ""
} else {
  glue("-ieffective_sample_size={opt$`effective-sample`}")
}
# ... then use {eff_sample_param} in command
```

**Rationale:** DNAnexus JSON parser cannot handle "NaN" string. Omit parameter entirely when NA.

**Files Modified:**
- jobs/09_rebuild_lassosum_job/scripts/submit_lassosum.R:128-146

## Verification Status

### Current Test Run (2025-10-29 18:40 EST)
- Job 08 (LDpred2): job-J419PxQJzG99ZjB01KgjYvKV - Running
- Job 09 (Lassosum): job-J419PyQJzG92zZgzq3zY9Jvk - Running
- Job 10 (PRS-CS): Not yet tested with latest fixes

### Test Case
- Gene: APOE
- Cell type: Ast (astrocytes)
- Chromosome: 19
- Mode: Test outputs (/test_outputs/)

## Deployment Details

### Final Applet IDs
- Job 08: applet-J419Pv8JzG956QFZJzY9pZQb
- Job 09: applet-J419PvjJzG9P0P4J3BX7J8Yz
- Job 10: applet-J418xG0JzG99P0GP7zvpXj8G (needs redeploy with bash fix)

### Docker Container
- Image: ghcr.io/jhbiostatcenter/parkukb-analysis:2.3
- bigsnpr version: 1.12.15
- All jobs use same container successfully

## Lessons Learned

1. **Optional inputs need existence checks:** Don't assume optional input directories exist in bash scripts.

2. **Check Docker container versions:** Always verify package versions in Docker container match what scripts expect.

3. **Job 07 worked because:** It has no optional array inputs and uses simpler R code patterns.

4. **API documentation critical:** bigsnpr function signatures changed between versions. Need to match container version.

5. **Test iteratively:** Each fix revealed the next issue. Multiple deploy cycles were necessary.

## Files Created

- scripts/JOBS_8_9_10_FAILURE_ANALYSIS.md - Initial failure investigation
- scripts/JOBS_8_9_10_SUMMARY.md - Earlier session documentation
- scripts/JOBS_8_9_10_FIXES_APPLIED.md - This file
- scripts/diagnostic_test.sh - Diagnostic script (unused)
- Brief.md - Session context for compact mode

## Next Steps

1. **Verify Jobs 08 & 09 complete successfully** (currently running)
2. **Redeploy Job 10** with bash fix (Fix 1) if Jobs 08/09 succeed
3. **Test Job 10** smoke test
4. **Run full chr19 test cohort** if smoke tests pass
5. **Consider production runs** across all chromosomes

## Cost Impact

Multiple failed runs consumed resources:
- Approximately 15-20 failed job executions during debugging
- Each ~2-3 minutes runtime on mem3_ssd1_v2_x32 instances
- Docker pulls add ~1 minute each time
- Estimated cost: Small but non-trivial (instance costs minimal for 2-3 min runs)

## Prevention for Future Jobs

1. Add bash existence checks for all optional inputs
2. Document bigsnpr version requirements in job README files
3. Consider pinning bigsnpr version in Docker container
4. Add smoke tests to CI/CD before production deployment
5. Test with minimal data locally before DNAnexus deployment where possible

## Container Distribution Strategy

### Issue: Repeated GHCR Pulls in Production

For production runs with 1000s of parallel jobs, pulling the 3-4 GB container from GHCR repeatedly can:
- Add 1-2 minutes to each job startup
- Consume significant bandwidth
- Each DNAnexus worker pulls independently

### Solution: DNAnexus Asset

Upload container as a DNAnexus asset for production:
- Container stored once on DNAnexus internal storage
- Workers load in seconds instead of minutes
- No external network traffic
- More cost-effective at scale

### Implementation

Scripts created in `scripts/`:
1. **setup_linux_env.sh** - Setup Python venv and dx-toolkit on Linux
2. **patch_dx_docker.sh** - Fix Python 3 compatibility bug in dx-docker
3. **upload_container_asset.sh** - Upload container to DNAnexus
4. **update_jobs_with_asset.sh** - Update dxapp.json files with asset ID

See `scripts/CONTAINER_ASSET_SETUP.md` for complete workflow.

### Known Issue: dx-docker Python 3 Bug

dx-docker has a bytes/string incompatibility in Python 3:
```python
# Line 311: returns bytes but expects string
image_id_list = shell_suppress(["docker", "images", "-q", "--no-trunc"]).split("\n")
```

**Fix:** `patch_dx_docker.sh` adds `.decode("utf-8")` to all `subprocess.check_output()` calls.

**Note:** This bug only affects container asset creation, not regular DNAnexus workflows.
