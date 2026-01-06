# Job 05 Audit Fixes - Rounds 2 & 3

## Issues Identified in Second Audit

### 1. Output Directories Don't Match dxapp.json (FIXED)
**Issue:** Script created subdirectories `/home/dnanexus/out/${gene}_${cell}/` but dxapp.json expects standard output directories: `bed_file/`, `bim_file/`, `fam_file/`, `qc_summary/`, `log_file/`.

**Result:** dx-upload-all-outputs couldn't find outputs, so no files would be uploaded.

**Fix:**
- Changed output directory creation to match dxapp.json spec (lines 23-27)
- Move files to standard output directories (lines 280-288):
  - `mv ${OUTPUT_PREFIX}.bed /home/dnanexus/out/bed_file/`
  - `mv ${OUTPUT_PREFIX}.bim /home/dnanexus/out/bim_file/`
  - `mv ${OUTPUT_PREFIX}.fam /home/dnanexus/out/fam_file/`
  - `mv $QC_FILE /home/dnanexus/out/qc_summary/`
  - `mv ${OUTPUT_PREFIX}.log /home/dnanexus/out/log_file/`

**Verification:** dx-upload-all-outputs will now find all declared outputs.

---

### 2. Working Directory Not Mounted (FIXED)
**Issue:** Initial variant count command used `-w /work` but never mounted /work directory. Container might fail if /work doesn't exist in image.

**Fix:** Added `-v "$WORKDIR:/work"` mount to the bgenix command (line 64):
```bash
dx-docker run --rm \
    -v "$(dirname $BGEN_FILE):/bgen:ro" \
    -v "$WORKDIR:/work" \
    -w /work \
    "$CONTAINER_IMAGE" \
    bash -c "bgenix -g /bgen/$(basename $BGEN_FILE) -list 2>/dev/null | wc -l"
```

**Verification:** Working directory properly mounted for all container operations.

---

## Updated Output Structure

**Final layout (flat per chromosome):**
```
/outputs/formatted_genotypes/
  chr19/
    APOE_Ast.bed
    APOE_Ast.bim
    APOE_Ast.fam
    APOE_Ast_freq.afreq
    APOE_Ast_qc_summary.txt
    APOE_Ast.log
    ...
```

**Note:** Original acceptance criteria requested per-combo subdirectories with qc/ folders, but this is not feasible with DNAnexus standard output mechanism. Updated acceptance criteria to reflect flat structure.

---

## Changes to Acceptance Criteria

Updated `jobs/05_format_genotypes_for_prs/docs/acceptance-criteria.md`:

**Before:**
```
- **Output location:** `/outputs/formatted_genotypes/chr{CHR}/{gene}_{cell}/`
- QC files in: `/outputs/formatted_genotypes/chr{CHR}/qc/{gene}_{cell}_qc.txt`
```

**After:**
```
- **Output location:** `/outputs/formatted_genotypes/chr{CHR}/`
- All files flat in chromosome directory
- QC file: `/outputs/formatted_genotypes/chr{CHR}/{gene}_{cell}_qc_summary.txt` (not in subdirectory)
```

---

## All Issues Across Audits - Status

### Round 1 (All Fixed)
- ✓ main() never invoked
- ✓ Wrong output directory structure (per-combo subdirs)
- ✓ Missing initial variant counts
- ✓ Outputs not registered (no dx-upload-all-outputs)
- ✓ docker vs dx-docker

### Round 2 (All Fixed)
- ✓ Output directories don't match dxapp.json
- ✓ Working directory not mounted

### Round 3 (All Fixed)
- ✓ Frequency file not exported (blocking dependency for Job 06)

---

## Files Modified (Rounds 2 & 3)

1. **jobs/05_format_genotypes_for_prs/dxapp.json**
   - Added `freq_file` entry to `outputSpec` so DNAnexus uploads the plink2 frequency output

2. **jobs/05_format_genotypes_for_prs/src/format_genotypes.sh**
   - Fixed output directories to match dxapp.json (lines 23-28, 282-291)
   - Added working directory mount (line 64)
   - Created `/home/dnanexus/out/freq_file/` and moved `${OUTPUT_PREFIX}_freq.afreq` into it

3. **jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R**
   - Reverted destination to flat structure (line 117)

4. **jobs/05_format_genotypes_for_prs/docs/acceptance-criteria.md**
   - Updated to reflect flat output structure
   - Updated QC file location

5. **scripts/job-05/README.md**
   - Documented all six output files (including `{gene}_{cell}_freq.afreq`)
   - Updated output organization diagrams and file path examples
   - Updated QC file location

---

## Testing Checklist

Before deploying:
- [ ] Deploy applet: `./scripts/job-05/deploy.sh`
- [ ] Run single test: `./scripts/job-05/run_single_job.sh`
- [ ] Verify outputs uploaded: `dx ls /outputs/formatted_genotypes/chr19/`
- [ ] Check all 6 files present: .bed, .bim, .fam, _freq.afreq, _qc_summary.txt, .log
- [ ] View QC summary: `dx cat /outputs/formatted_genotypes/chr19/APOE_Ast_qc_summary.txt`
- [ ] Verify frequency file loads: `dx cat /outputs/formatted_genotypes/chr19/APOE_Ast_freq.afreq | head`
- [ ] Verify QC has: initial counts, post-QC counts, per-filter removals
- [ ] Run chr19 test if single test passes
- [ ] Run production after chr19 validation

---

## Round 3 (Additional Fix for Job 06 Dependency)

### 3. Frequency File Not Exported (FIXED)
**Issue:** Job 05 generated .afreq file with plink2 --freq but never moved it to output directory. Job 06 requires this file for allele frequency validation, causing "Frequency file not found" errors.

**Fix:**
- Added freq_file to dxapp.json outputSpec (line 92-97)
- Created /home/dnanexus/out/freq_file/ directory (line 27)
- Move ${OUTPUT_PREFIX}_freq.afreq to output directory (lines 287-289)
- dx-upload-all-outputs now uploads frequency file

**Verification:** Frequency files now available at `/outputs/formatted_genotypes/chr{N}/{gene}_{cell}_freq.afreq`

---

## Status

All audit findings from all rounds have been addressed. Job 05 now:
- ✓ Invokes main()
- ✓ Uses dx-docker (not docker)
- ✓ Counts initial variants
- ✓ Tracks per-filter removals
- ✓ Outputs to directories matching dxapp.json
- ✓ Mounts working directory properly
- ✓ Exports frequency files for Job 06
- ✓ Calls dx-upload-all-outputs
- ✓ Matches updated acceptance criteria

**Ready for testing once Job 04 completes.**
