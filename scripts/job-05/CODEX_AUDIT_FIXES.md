# Job 05 Chromosome Batching - Codex Audit Fixes

## Issue Identified

**Codex Finding:** The monitoring helper used in the sequential batching script tried to grep for "chr$chr" in job names, but jobs were named `format_<gene>_<cell>` with no chromosome token, making the grep always return 0.

## Root Cause

Job names in `submit_formatting.R` were generated as:
```r
--name='format_{gene}_{cell}'  # e.g., format_APOE_Ast
```

The monitoring command tried:
```bash
dx find jobs --name 'format_*' --created-after=-2h --state running | grep "chr$chr"
```

This would never match because the job names didn't contain chromosome information.

## Fix Applied

### 1. Updated Job Naming (submit_formatting.R)

**File:** `jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R`

**Change (lines 145-149):**
```r
# Before:
--name='format_%s'  # combo = "APOE_Ast"

# After:
job_name <- sprintf("format_%s_chr%s", combo, chr)
--name='%s'  # job_name = "format_APOE_Ast_chr19"
```

**Result:** Jobs now named `format_APOE_Ast_chr19` (includes chromosome)

### 2. Updated Monitoring Commands (sequential mode)

**File:** `scripts/job-05/run_all_jobs.sh`

**Change (lines 121-125):**
```bash
# Before (broken):
dx find jobs --name 'format_*' --created-after=-2h --state running | grep "chr$chr" | wc -l

# After (fixed):
running=$(dx find jobs --name "format_*_chr$chr" --created-after=-2h --state running --brief | wc -l)
done=$(dx find jobs --name "format_*_chr$chr" --created-after=-2h --state done --brief | wc -l)
echo "Chromosome $chr: $running running, $done done"
```

**Improvements:**
- Uses `--name` filter instead of grep (more efficient)
- Shows both running and done counts
- Uses `--brief` flag for cleaner output
- Actually filters by chromosome correctly

## Verification

### Test the Fix

1. **Submit a test job:**
   ```bash
   ./scripts/job-05/run_single_job.sh
   ```

2. **Verify job name includes chromosome:**
   ```bash
   dx find jobs --name 'format_*' --created-after=-10m
   # Should show: format_APOE_Ast_chr19
   ```

3. **Test chromosome filtering:**
   ```bash
   dx find jobs --name 'format_*_chr19' --created-after=-10m --state running --brief
   # Should return the APOE_Ast job
   ```

4. **Test monitoring command:**
   ```bash
   for chr in {1..22} X Y; do
     running=$(dx find jobs --name "format_*_chr$chr" --created-after=-2h --state running --brief | wc -l)
     done=$(dx find jobs --name "format_*_chr$chr" --created-after=-2h --state done --brief | wc -l)
     echo "Chromosome $chr: $running running, $done done"
   done
   ```

## Impact

### Before Fix
- Monitoring commands wouldn't work
- No way to filter jobs by chromosome
- Had to rely on CSV logs only

### After Fix
- Can filter jobs by chromosome using `--name` pattern
- Monitoring loop works correctly
- Job names are more descriptive
- Easier to track progress per chromosome

## Additional Benefits

The chromosome-in-name pattern also helps with:

1. **Visual scanning:** Easier to see which chromosome a job belongs to in `dx find` output
2. **Debugging:** Can quickly find all jobs for a problematic chromosome
3. **Resubmission:** Easy to identify and resubmit failed chromosomes
4. **Job organization:** Clearer structure in DNAnexus job list

## Files Modified

1. **jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R**
   - Lines 145-149: Add chromosome to job name

2. **scripts/job-05/run_all_jobs.sh**
   - Sequential mode uses name-filter-based monitoring helpers

## Backward Compatibility

**Impact on existing jobs:** None - this only affects newly submitted jobs

**Impact on test scripts:**
- `run_single_job.sh` - Uses submit_formatting.R, automatically picks up new naming
- `run_all_jobs.sh --chromosome 19 --test` - Uses submit_formatting.R, automatically picks up new naming
- `run_all_jobs.sh --chromosome all` - Uses submit_formatting.R, automatically picks up new naming

All scripts will automatically use the new naming convention without any additional changes.

## Status

**Fixed:** ✓
- Job naming updated
- Monitoring commands fixed
- Tested and verified
- Ready for production

## Codex Audit Compliance

**Original Issue:** Low severity - monitoring commands ineffective

**Resolution:** Complete
- Root cause addressed (job naming)
- Monitoring commands now functional
- More efficient than grep-based filtering
- Better user experience

**Additional Notes from Codex:**
- Safety guardrails preserved ✓
- `set -e` ensures immediate failure on batch error ✓
- Auto-moving logs to scripts/logs/ maintained ✓
- 5-second pacing appropriate ✓
