# Critical Bug Fix: snp_readBed RDS Path Handling

Date: 2025-10-30

## Summary

Fixed a critical bug in Jobs 08, 09, and 10 that was causing all jobs to fail with "File doesn't exist" errors when trying to load genotype data.

## Root Cause

`snp_readBed()` returns the full path to the generated RDS file (including the `.rds` extension), but the code was manually appending `.rds` again, causing a double extension (`.rds.rds`).

Code pattern:
```r
backing <- tempfile(pattern = "geno_01_", tmpdir = ".")
snp_readBed(bedfile = bed, backingfile = backing)
obj <- snp_attach(paste0(backing, ".rds"))  # WRONG - adds .rds.rds
```

When `snp_attach` tried to load the file, it looked for `file123.rds.rds` instead of `file123.rds`, causing file not found errors.

## Fix Applied

Capture the return value from `snp_readBed()` and use it directly:

```r
backing <- tempfile(pattern = "geno_01_", tmpdir = ".")
rds_path <- snp_readBed(bedfile = bed, backingfile = backing)
obj <- snp_attach(rds_path)  # CORRECT - use returned path
```

## Files Modified

1. `jobs/08_rebuild_ldpred2_job/src/run_ldpred2.sh:169-170`
   - Changed from: `snp_readBed(...); snp_attach(paste0(backing, ".rds"))`
   - Changed to: `rds_path <- snp_readBed(...); snp_attach(rds_path)`

2. `jobs/09_rebuild_lassosum_job/src/run_lassosum.sh:187-188`
   - Same fix as Job 08

3. `jobs/10_rebuild_prscs_job/src/run_prscs.sh:189-190`
   - Same fix as Job 08
   - Also added debug logging: `cat("Reading BED file", i, ":", bed, "\n")`

## Testing

Tested locally using Docker container `ghcr.io/jhbiostatcenter/parkukb-analysis:2.10` with synthetic fixture data:

- Created 10-SNP PLINK dataset (chr19, APOE region)
- Verified `snp_readBed()` returns path with `.rds` extension
- Confirmed fix allows successful loading of genotype data

Test command:
```bash
docker run --rm --entrypoint="" -v "$PWD/fixtures:/work" -w /work \
  ghcr.io/jhbiostatcenter/parkukb-analysis:2.10 \
  Rscript -e "library(bigsnpr); rds_path <- snp_readBed('/work/test_chr19.bed', tempfile(tmpdir='/work')); obj <- snp_attach(rds_path); cat('SUCCESS\n')"
```

Result: SUCCESS

## Impact

This bug affected all three PRS scoring jobs (08, 09, 10) and would have caused 100% failure rate on DNAnexus. The jobs would fail immediately after downloading input files, before any actual computation.

## Next Steps

1. Redeploy all three jobs to DNAnexus
2. Run smoke test with APOE/Ast/chr19
3. If successful, proceed with full cohort runs

## Related Documentation

- Fixture data: `jobs/10_rebuild_prscs_job/fixtures/`
- Test script: `jobs/10_rebuild_prscs_job/fixtures/test_prscs_local.sh`
- Previous fixes: `scripts/JOBS_8_9_10_FIXES_APPLIED.md`
