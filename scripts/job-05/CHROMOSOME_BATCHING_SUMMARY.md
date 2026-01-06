# Job 05: Chromosome Batching Implementation

## Summary

Created a new submission script that processes all chromosomes as separate batches instead of one large batch. This provides better monitoring and easier error recovery.

## Changes Made

### New option: `run_all_jobs.sh --mode sequential`

**Location:** `scripts/job-05/run_all_jobs.sh`

**Purpose:** Submit ~935 formatting jobs as 24 separate chromosome batches (1-22, X, Y) with per-chromosome logs.

**How it works:**
1. Prompts for chr19 test validation (same as the bulk option)
2. Requires double confirmation: "yes" + "CONFIRM"
3. Loops through chromosomes 1-22, X, Y
4. For each chromosome:
   - Calls `submit_formatting.R --chromosome $CHR`
   - Moves log file to `scripts/logs/`
   - Pauses 5 seconds before next batch
5. Provides monitoring commands for tracking per-chromosome progress

### Updated File: README.md

**Location:** `scripts/job-05/README.md`

**Changes:**
- Documented sequential mode for `run_all_jobs.sh`
- Added detailed documentation section for the option
- Documented benefits over single-batch approach

## Comparison: Single Batch vs Chromosome Batches

### Option 1: bulk submission

**Command:**
```bash
./scripts/job-05/run_all_jobs.sh --chromosome all --mode bulk
```

**Characteristics:**
- Submits all 935 jobs at once
- Single submission log
- Simpler execution
- Harder to monitor per-chromosome

**Best for:** Quick production runs when monitoring is less critical

### Option 2: sequential submission

**Command:**
```bash
./scripts/job-05/run_all_jobs.sh --chromosome all --mode sequential
```

**Characteristics:**
- Submits 24 separate batches (~39 jobs per chromosome)
- 24 submission logs (one per chromosome)
- Easier to monitor per-chromosome progress
- Easier to identify chromosome-specific failures
- Can resubmit individual chromosomes if needed
- 5-second pause between batches

**Best for:** Production runs where monitoring and error recovery matter (or when re-running a single chromosome via `--chromosome <id>`).

## Audit Checklist

Before running, verify:

### 1. Script Logic

- [ ] Loop covers all 24 chromosomes (1-22, X, Y)
- [ ] Paths match existing structure
- [ ] Log files moved to scripts/logs/
- [ ] 5-second pause between batches is reasonable
- [ ] Confirmation prompts match existing pattern
- [ ] Error handling preserves safety checks

### 2. Submission Parameters

Verify these match bulk submission mode:
- [ ] Source: `/outputs/extracted_genotypes`
- [ ] Destination: `/outputs/formatted_genotypes`
- [ ] Default QC thresholds (MAF, HWE, geno)
- [ ] No additional flags introduced

### 3. Monitoring Guidance

Verify end-of-script commands:
- [ ] Per-chromosome monitoring command correct
- [ ] Completion counting command correct
- [ ] Output checking paths correct

### 4. Safety Features

- [ ] Virtual environment check
- [ ] dx CLI check
- [ ] Login status check
- [ ] chr19 validation prompt
- [ ] Final confirmation prompt (requires "CONFIRM")

## Testing Plan

**Before production:**

1. **Dry run (recommended):**
   ```bash
   # Preview sequential submission without launching jobs
   ./scripts/job-05/run_all_jobs.sh --chromosome all --mode sequential --dry-run
   ```

2. **Single chromosome test:**
   ```bash
   # Manually submit one chromosome to verify pattern
   source .venv/bin/activate
   Rscript jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R \
     --chromosome 1 \
     --source /outputs/extracted_genotypes \
     --destination /outputs/formatted_genotypes
   ```

3. **Verify log file handling:**
   ```bash
   # Check log created and moved correctly
   ls -lh scripts/logs/formatting_submission_*_chr1.csv
   ```

4. **Monitor single chromosome:**
   ```bash
   # Verify monitoring commands work
   dx find jobs --name 'format_*' --created-after=-1h --state running
   ```

5. **Full production (if tests pass):**
   ```bash
   ./scripts/job-05/run_all_jobs.sh --chromosome all --mode sequential
   ```

## Expected Behavior

### During Execution

```
================================================================
Submitting chromosome 1...
================================================================

[1/39] GENE1_CELL1 (chr1)... ✓ job-...
[2/39] GENE1_CELL2 (chr1)... ✓ job-...
...
[39/39] GENE39_CELL11 (chr1)... ✓ job-...

Pausing 5 seconds before next chromosome...

================================================================
Submitting chromosome 2...
================================================================
...
```

### After Completion

**Submission logs:**
```
scripts/logs/
  formatting_submission_20251027_190000_chr1.csv
  formatting_submission_20251027_190030_chr2.csv
  ...
  formatting_submission_20251027_190530_chrX.csv
  formatting_submission_20251027_190535_chrY.csv
```

**Each log contains:**
- gene
- cell_type
- chromosome
- job_id
- status (submitted/failed/file_not_found)
- timestamp

## Rollback Plan

If issues arise:

1. **Cancel running jobs:**
   ```bash
   dx find jobs --name 'format_*' --created-after=-2h --state running \
     | xargs -I {} dx terminate {}
   ```

2. **Use single-batch approach instead:**
   ```bash
   ./scripts/job-05/run_all_jobs.sh --chromosome all --mode bulk
   ```

3. **Resubmit specific chromosomes:**
   ```bash
   Rscript jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R \
     --chromosome 19 \
     --source /outputs/extracted_genotypes \
     --destination /outputs/formatted_genotypes
   ```

## Cost & Runtime

**Same as single batch:**
- Total cost: ~£3.00
- Per-job runtime: ~10 minutes
- Wall-clock time: ~10 minutes (parallel execution)
- Submission overhead: ~2 minutes (5 seconds × 24 chromosomes)

## Benefits of Chromosome Batching

1. **Better monitoring**: Track progress per chromosome
2. **Easier debugging**: Identify chromosome-specific issues
3. **Granular logs**: Separate log per chromosome
4. **Selective resubmission**: Rerun only failed chromosomes
5. **Platform friendliness**: Small pauses between batches

## Next Steps After Review

1. Review this document
2. Check sequential mode logic in run_all_jobs.sh
3. Verify paths and parameters
4. Test with single chromosome (chr1)
5. If successful, proceed with full production run
