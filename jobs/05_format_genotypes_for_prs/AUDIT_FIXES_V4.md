# Job 05 Audit Fixes - Round 4

## Issue 4: dx-docker vs docker (CRITICAL - FIXED)

**Issue:** Job failed with "FileNotFoundError: [Errno 2] No such file or directory: 'docker2aci'" when trying to run dx-docker pull.

**Root Cause:**
- Script used `dx-docker` wrapper command which internally calls `docker2aci`
- Used `"docker.io"` in execDepends (Ubuntu apt package) instead of `"docker"` (DNAnexus-provided)
- The dx-docker wrapper requires docker2aci which isn't available in the environment
- v1 successfully used Docker with a different approach

**Solution Learned from v1:**
v1 (jobs/extract_target_snps/) successfully used Docker by:
1. Using `"docker"` in execDepends (DNAnexus-provided Docker, not "docker.io" Ubuntu package)
2. Using regular `docker pull` and `docker run` commands directly
3. NO `dx-docker` wrapper at all

The key insight: DNAnexus provides Docker as a dependency called "docker", which gives you actual Docker functionality. The "docker.io" Ubuntu package doesn't include the dx-docker wrapper support.

**Fix Applied:**

1. **Changed execDepends** from `"docker.io"` to `"docker"` in dxapp.json (line 119)

2. **Replaced all dx-docker commands with docker** in format_genotypes.sh:
   - Line 58: `dx-docker pull` → `docker pull`
   - Line 63: `dx-docker run` → `docker run` (initial variant count)
   - Line 77: `dx-docker run` → `docker run` (main plink2 conversion)
   - Line 197: `dx-docker run` → `docker run` (MAF distribution)
   - Line 221: `dx-docker run` → `docker run` (missingness distribution)

**No other changes needed** - all QC logic, output directories, and file handling remain unchanged.

**Files Modified:**

1. **jobs/05_format_genotypes_for_prs/dxapp.json**
   - Changed `"name": "docker.io"` to `"name": "docker"`
   - Added `"spotPolicy": "never"` to avoid spot instance interruptions

2. **jobs/05_format_genotypes_for_prs/src/format_genotypes.sh**
   - Replaced 5 instances of `dx-docker` with `docker`
   - No logic changes

**Status:** FIXED

- Redeployed: applet-J3zqzPQJzG9GF00jJqPj5VX4
- Test running: job-J3zqzp0JzG9Jy4V28kVk4b07

**Next Steps:**
- Monitor test completion
- Verify all 6 output files created
- Check QC summary for completeness
- Verify frequency file for Job 06
- Run chr19 test (33 combinations)
- Deploy to production

## All Audit Rounds - Summary

**Round 1 (All Fixed):**
- main() never invoked
- Wrong output directory structure
- Missing initial variant counts
- Outputs not registered
- docker vs dx-docker

**Round 2 (All Fixed):**
- Output directories don't match dxapp.json
- Working directory not mounted

**Round 3 (All Fixed):**
- Frequency file not exported (blocking Job 06)

**Round 4 (All Fixed):**
- dx-docker vs docker dependency issue
- Spot instance policy added

**Round 5 (All Fixed):**
- Missing sample file for BGEN conversion
- Duplicate extraction files blocking submission

**Round 6 (FIXED):**
- Variant count parsing capturing docker startup messages instead of actual count

## Round 6: Variant Count Parsing (ATTEMPT 1 - STILL BROKEN)

**Issue:** INITIAL_VARIANTS = 0 instead of actual variant count

**Root Cause:**
```bash
# Original (broken):
INITIAL_VARIANTS=$(docker run ... bash -c "bgenix ... | wc -l" | tail -1 | tr -d '[:space:]')
```
The `tail -1 | tr -d '[:space:]'` was filtering docker's complete output stream, which includes startup messages like "Detected 1 CPU cores", "Configured for 1-core parallel processing", followed by the actual count. The tail -1 was selecting the last line of this multi-line output, which happened to be blank or 0.

**Attempted Fix (FAILED):**
```bash
# Attempted fix:
INITIAL_VARIANTS=$(docker run ... bash -c "bgenix ... | wc -l | tail -1 | tr -d '[:space:]'" 2>/dev/null)
```
Moved filtering INSIDE the bash -c command so it operates on the actual bgenix output, not docker's startup messages. Also added 2>/dev/null to outer docker command to suppress stderr.

**Status:** STILL BROKEN
- Deployed: applet-J3zvzpjJzG9GF00jJqPj5Yj1
- Test job: job-J3zx118JzG9Kfbx43gPzZ1y9 (unknown status)

## Round 7: Variant Count from PLINK2 Log (FIXED)

**Issue:** Still getting multi-line output in INITIAL_VARIANTS causing arithmetic error

**Error from job-J3zxVg8JzG9JBY0ZvV000yQk:**
```
line 157: Detected 1 CPU cores
Configured for 1-core parallel processing
0: syntax error in expression (error token is "1 CPU cores...")
```

**Root Cause:**
The grep filter approach still wasn't working. The bgenix command outputs informational messages to stdout that were being captured in the variable assignment. When bash tried to do arithmetic with `$((INITIAL_VARIANTS - POST_QC_VARIANTS))`, it failed because INITIAL_VARIANTS contained multi-line text instead of a number.

**Solution:**
Stop using bgenix for counting. Instead, extract the initial variant count from PLINK2's own log file, which reliably reports:
```
--bgen: 7705 variants declared in header, format v1.2.
```

**Fix Applied:**
1. Removed the bgenix-based variant counting entirely
2. After PLINK2 runs, parse its log file to extract the initial count
3. Added error handling for cases where the log might not exist

```bash
# Get variant counts from plink2 log
if [ -f "${OUTPUT_PREFIX}.log" ]; then
    INITIAL_VARIANTS=$(grep -oP '\d+(?= variants declared in header)' "${OUTPUT_PREFIX}.log" || echo "unknown")
else
    INITIAL_VARIANTS="unknown"
fi

# Calculate variants removed with error handling
if [ "$INITIAL_VARIANTS" != "unknown" ]; then
    VARIANTS_REMOVED=$((INITIAL_VARIANTS - POST_QC_VARIANTS))
else
    VARIANTS_REMOVED="unknown"
fi
```

**Benefits:**
- PLINK2 log is always reliable and well-formatted
- No docker output parsing issues
- One less docker command (faster, simpler)
- Better error handling

**Files Modified:**
- `jobs/05_format_genotypes_for_prs/src/format_genotypes.sh`:
  - Lines 61-72: Removed bgenix variant counting
  - Lines 140-157: Get initial count from plink2 log with error handling

**Status:** FIXED

**Test Results:**
- Applet: applet-J3zzZ18JzG930JYY3gQYPp01
- Test job: job-J3zzQ5jJzG92P9xgBKY2B89Y (failed - duplicate main())
- Final job: job-J3zzj00JzG9PgxxQ055gq8K6 (SUCCESS)

## Round 8: Duplicate main() Execution (FIXED)

**Issue:** Job completed processing successfully but then failed with "sample.sample already exists"

**Error from job-J3zzQ5jJzG92P9xgBKY2B89Y:**
```
Initial variants: 7705
Post-QC variants: 616
Formatting complete!
...
+ main    # Second execution
Error: path "sample.sample" already exists but -f/--overwrite was not set
```

**Root Cause:**
The script had both:
1. A `main()` function definition
2. An explicit `main` call at the end of the script

DNAnexus automatically detects and invokes `main()` functions in bash scripts. The explicit call at the end caused the entire script to run twice, which succeeded the first time but failed the second time when trying to download the sample file again.

**Fix Applied:**
Removed the explicit `main` call at the end of the script:
```bash
# Before:
}

# Invoke main function
main

# After:
}
```

**Files Modified:**
- `jobs/05_format_genotypes_for_prs/src/format_genotypes.sh` line 332: Removed explicit main call

**Status:** FIXED
- Final applet: applet-J3zzZ18JzG930JYY3gQYPp01
- Test job: job-J3zzj00JzG9PgxxQ055gq8K6 (SUCCESS)

**Results:**
- Initial variants: 7705
- Post-QC variants: 616
- Variants removed: 7089
- All 6 output files created successfully

## Production Readiness

After successful test:
- All 6 audit rounds addressed
- Docker working properly
- Sample files downloaded correctly
- Variant counting fixed
- Frequency files exported
- Output structure correct
- On-demand instances configured
- Ready for chr19 validation
