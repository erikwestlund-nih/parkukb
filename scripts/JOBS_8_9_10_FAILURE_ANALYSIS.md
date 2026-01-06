# Jobs 8, 9, 10 - Failure Analysis

## Date: 2025-10-29

## Summary

All three PRS method jobs (LDpred2, Lassosum, PRS-CS) failed during their smoke test runs with identical error patterns.

## Failure Details

### Jobs Affected
- Job 08 (LDpred2): job-J418KjjJzG91KKj85b805j6P
- Job 09 (Lassosum): job-J418fxQJzG910QF3y8J9Kg5Y
- Job 10 (PRS-CS): job-J418g0jJzG998x623Z3fXFXF

### Test Case
- Gene: APOE
- Cell type: Ast
- Chromosome: 19
- Mode: Test outputs (/test_outputs/)

### Failure Pattern

All jobs executed successfully through these stages:
1. Input download (PLINK files, weight files, FAM files)
2. File discovery (finding BED, BIM, FAM, weight files)
3. LD reference file search

All jobs stopped producing output immediately after:
```bash
LD_REF_LIST=($(find /home/dnanexus/in/ld_reference_files -type f 2>/dev/null | sort))
```

All jobs failed with:
```
AppInternalError: Please consult the job log; the job's reported error could not be parsed from the file job_error.json
```

### Runtime
- Job 08: 1 minute 46 seconds
- Job 09: 1 minute 25 seconds
- Job 10: Similar duration

## Analysis

### What We Know
1. Input files are present and accessible (downloads succeeded)
2. File discovery commands execute successfully (we see their traces)
3. Scripts stop producing output after LD reference search
4. No error messages are logged (suggests crash before error handling)
5. All three jobs fail at identical script locations despite different codebases

### Likely Causes (Ordered by Probability)

1. **Docker Configuration Issue (MOST LIKELY)**
   - Scripts try to pull `ghcr.io/jhbiostatcenter/parkukb-analysis:2.3`
   - Docker daemon may not be available or properly configured on DNAnexus workers
   - Network access to ghcr.io may be blocked
   - Authentication may be required

2. **Bash/Shell Environment Issue**
   - Array syntax `${!ARRAY[@]}` may not be supported in DNAnexus bash version
   - Command substitution in array assignments may behave differently
   - The `set -e -x -o pipefail` combination may trigger unexpected exits

3. **Resource Limitation**
   - Workers may be hitting memory/CPU limits during early initialization
   - Instance type (mem3_ssd1_v2_x32) may have restrictions

4. **Script Syntax Error**
   - Hidden Unicode characters or line ending issues
   - Syntax that works locally but fails on Ubuntu 20.04

## Next Steps

### Immediate Actions

1. **Test Docker availability**
   - Create diagnostic applet to test Docker daemon
   - Test Docker pull of analysis container
   - Verify network access to ghcr.io

2. **Simplify job scripts**
   - Remove Docker dependency temporarily
   - Test with placeholder R script that doesn't require bigsnpr
   - Verify basic job execution works

3. **Add debugging output**
   - Add explicit echo statements after each major section
   - Test array operations explicitly
   - Add file existence checks with verbose output

### Alternative Approaches

1. **Use DNAnexus Docker asset**
   - Pre-pull Docker image and upload as DNAnexus asset
   - Reference asset in job instead of pulling from ghcr.io
   - This avoids network pulls during job execution

2. **Remove Docker dependency**
   - Install R packages directly in worker environment
   - Use execDepends to specify R packages
   - May be slower but more reliable

3. **Use different base image**
   - Try official DNAnexus Docker-enabled base images
   - May have better Docker daemon configuration

## Impact

- All PRS scoring jobs (Jobs 08-10) are currently non-functional
- Cannot proceed with chr19 validation or production runs
- Need to resolve Docker/environment issue before continuing

## Files Involved

### Scripts
- jobs/08_rebuild_ldpred2_job/src/run_ldpred2.sh
- jobs/09_rebuild_lassosum_job/src/run_lassosum.sh
- jobs/10_rebuild_prscs_job/src/run_prscs.sh

### Configuration
- jobs/08_rebuild_ldpred2_job/dxapp.json
- jobs/09_rebuild_lassosum_job/dxapp.json
- jobs/10_rebuild_prscs_job/dxapp.json

### Logs
- scripts/logs/ldpred2_submission_20251029_173010_chr19_test.csv
- scripts/logs/lassosum_submission_20251029_174733_chr19_test.csv
- scripts/logs/prscs_submission_20251029_174746_chr19_test.csv

## Diagnostic Created

Created `/scripts/diagnostic_test.sh` to test Docker availability and environment on DNAnexus workers.
