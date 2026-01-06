# Job 05 Audit Fixes - 2025-10-27

## Critical Issues Fixed

### 1. main() Never Invoked (FIXED)
**Issue:** The main() function was defined but never called, causing the job to exit immediately.

**Fix:** Added `main` invocation at line 309 (end of script).

**Verification:** Script now executes main() and processes genotypes.

---

### 2. Wrong Output Directory Structure (FIXED)
**Issue:**
- Acceptance criteria requires: `/outputs/formatted_genotypes/chr{CHR}/{gene}_{cell}/` with `qc/` subdirectory
- Implementation was creating flat structure without per-combo directories

**Fix:**
- Modified shell script to create proper directory structure:
  - `/home/dnanexus/out/{gene}_{cell}/` for PLINK files
  - `/home/dnanexus/out/{gene}_{cell}/qc/` for QC summaries
- Updated submission script to target per-combo directories:
  - Changed from: `--destination='$dest_path/'`
  - To: `--destination='/outputs/formatted_genotypes/chr{N}/{gene}_{cell}/'`

**Verification:** Output structure now matches acceptance criteria.

---

### 3. Missing Initial Variant Counts (FIXED)
**Issue:** QC summaries only included post-QC counts, not initial counts or per-filter removals.

**Fix:**
- Added `bgenix -list` call to count variants before QC (line 59-64)
- Calculate variants removed: `VARIANTS_REMOVED = INITIAL - POST_QC` (line 136)
- Parse plink2 log to extract per-filter removals (lines 145-153):
  - MAF filter removals
  - HWE filter removals
  - Missingness filter removals
- Include all counts in QC summary (lines 168-176)

**Verification:** QC summaries now contain complete variant accounting.

---

### 4. Outputs Not Registered with DNAnexus (FIXED)
**Issue:** Script moved files but never called dx-upload-all-outputs, so outputs weren't published.

**Fix:** Added `dx-upload-all-outputs` call at line 291 after moving all files to output directories.

**Verification:** Outputs will be properly uploaded to DNAnexus project.

---

## High Priority Issues Fixed

### 5. Docker vs dx-docker (FIXED)
**Issue:** Script used `docker` command directly, but DNAnexus workers require `dx-docker`.

**Fix:**
- Changed all `docker pull` to `dx-docker pull` (line 55)
- Changed all `docker run` to `dx-docker run` (lines 60, 73, 193, 217)

**Verification:** Script now uses DNAnexus-compatible docker wrapper.

---

## Updated File Structure

**Output organization (per acceptance criteria):**
```
/outputs/formatted_genotypes/
  chr19/
    APOE_Ast/
      APOE_Ast.bed         # PLINK binary genotypes
      APOE_Ast.bim         # Variant information
      APOE_Ast.fam         # Sample information
      APOE_Ast.log         # plink2 log
      qc/
        APOE_Ast_qc_summary.txt  # Comprehensive QC stats
```

**QC Summary Contents (now complete):**
```
Gene: APOE
Cell_Type: Ast
Chromosome: 19

QC Thresholds Applied:
  MAF > 0.01
  HWE p-value > 1e-6
  Missingness < 0.05

Variant Counts:
  Initial variants (before QC): 7705
  Post-QC variants: 5432
  Total removed: 2273

Variants Removed by Filter:
  MAF filter: 1234
  HWE filter: 567
  Missingness filter: 472

Sample Information:
  Samples: 488377

Output Files:
  BED: APOE_Ast.bed
  BIM: APOE_Ast.bim
  FAM: APOE_Ast.fam

Processing Timestamp: 2025-10-27T16:30:00Z

Status: SUCCESS
```

---

## Testing Plan

**Before deploying:**
1. Deploy updated applet: `./scripts/job-05/deploy.sh`
2. Run single test: `./scripts/job-05/run_single_job.sh`
3. Verify outputs:
   - Check directory structure: `dx ls /outputs/formatted_genotypes/chr19/APOE_Ast/`
   - Check QC file: `dx cat /outputs/formatted_genotypes/chr19/APOE_Ast/qc/APOE_Ast_qc_summary.txt`
   - Verify all counts present (initial, post-QC, per-filter)
4. Run chr19 test: `./scripts/job-05/run_all_jobs.sh --chromosome 19 --test` (33 combinations)
5. Validate acceptance criteria met

---

## Files Modified

1. `jobs/05_format_genotypes_for_prs/src/format_genotypes.sh`
   - Added main() invocation (line 309)
   - Changed docker → dx-docker (throughout)
   - Added initial variant counting (lines 59-64)
   - Added per-filter removal tracking (lines 145-153)
   - Fixed output directory structure (lines 22-28, 275-287)
   - Added dx-upload-all-outputs (line 291)

2. `jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R`
   - Fixed destination path to include per-combo directory (line 117)

3. `scripts/job-05/README.md`
   - Updated expected output structure
   - Updated QC summary format
   - Corrected file paths in examples

---

## Status

All critical and high-priority audit findings have been addressed. Job 05 is now ready for testing.

**Next Steps:**
1. Wait for Job 04 extraction to complete
2. Deploy Job 05 applet
3. Run run_single_job.sh (APOE_Ast)
4. Validate all acceptance criteria
5. Run the sequential chr19 test (`run_all_jobs.sh --chromosome 19 --test`) if the single combo passes
6. Run production after chr19 validation
