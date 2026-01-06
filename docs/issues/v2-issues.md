# v2 Issues and Things to Check

## Effective Sample Size (n_eff) Calculation

### Issue
The formula `n_eff = 1 / (SE^2)` produces unreliable values for eQTL data:

- eQTL studies have large standard errors (SE)
- `1 / (large_SE^2)` produces very small n_eff values (< 1)
- When averaged and rounded to integer, values become 0
- This causes downstream PRS calculations to fail

### Current Solution
Jobs 08, 09, and 10 now hardcode `n_eff = 424` for eQTL studies, matching v1 approach.

**Location:**
- `jobs/08_rebuild_ldpred2_job/src/run_ldpred2.sh:194`
- `jobs/09_rebuild_lassosum_job/src/run_lassosum.sh` (via beta_se calculation)
- `jobs/10_rebuild_prscs_job/src/run_prscs.sh:199`

### Things to Check

1. **Verify 424 is correct sample size** for the eQTL reference dataset being used
2. **Consider per-gene sample sizes** - some eQTL studies may have varying N across genes
3. **Check if eQTL weights include N_eff column** - if present, use that instead of hardcoding
4. **Validate with PI** that hardcoding is appropriate for this analysis
5. **Document in methods** that effective sample size is set to reference dataset size

### Alternative Approaches to Consider

- Extract actual sample sizes from eQTL source data
- Use N from harmonization job if available
- Implement per-gene sample size lookup table
- Use variance-based n_eff only for GWAS, not eQTL

### References

- v1 implementation: `/Users/erikwestlund/code/parkukb/jobs/gers/lassosum/resources/lassosum_gers_docker.R:112`
- Discussion: Session 2025-10-30

## bigsnpr S4 Object Serialization

### Issue
SFBM (Sparse File-Backed Matrix) objects cannot be serialized for parallel processing with `%dopar%`.

### Solution
Convert correlation matrices to SFBM format using `as_SFBM()` before passing to PRS functions:

```r
corr <- snp_cor(G, ind.col = ind_keep, size = 3 / 1000, ncores = n_threads)
corr <- as_SFBM(corr)  # Required for snp_lassosum2
```

**Location:** `jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:295`

### Things to Check

- Verify this conversion doesn't affect results
- Compare output correlation matrices before/after conversion
- Check memory usage implications

## Column Naming from snp_match()

### Issue
`snp_match()` returns columns named `beta`, `beta_se`, `n_eff` - NOT `beta_hat`.

### Solution
Use correct column names when accessing matched SNP data.

### Things to Check

- Search codebase for any remaining `beta_hat` references
- Document snp_match output schema
- Add validation checks for expected columns

## Backing File Path Construction

### Issue
Backing files have `.bk` extension, but simple concatenation creates `.bk.rds` instead of `.rds`.

### Solution
Use `sub("\\.bk$", ".rds", path)` to replace extension properly.

**Location:** `jobs/10_rebuild_prscs_job/src/run_prscs.sh:252`

### Things to Check

- Search for other instances of backing file path construction
- Consider helper function for consistent path handling
