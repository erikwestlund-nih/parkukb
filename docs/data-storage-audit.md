# Data Storage Strategy Audit - Jobs 01-06

**Date**: 2025-10-28
**Purpose**: Ensure consistent, organized data storage across all pipeline jobs with proper duplicate handling

## Executive Summary

**Current Status**: Jobs 04-06 use organized `/outputs/` structure. Jobs 01-03 are local/setup jobs. Legacy `/analysis_data/` directory contains scattered files from first implementation attempt that need cleanup.

**Key Finding**: The eQTL files referenced in the manifest are currently in `/analysis_data/eqtl_data/` and need to be migrated to the new organized structure.

**Recommendation**: Standardize on `/outputs/` for all pipeline data, add duplicate file detection, migrate eQTL files, archive old `/analysis_data/` structure.

---

## Current Directory Structure on DNAnexus

### /analysis_data/ (Legacy - First Implementation Attempt)

Subdirectories from scattered first attempt:

- `docker_images/` - Container images
- `eqtl_data/` - eQTL summary statistics (935 gene-cell combinations)
- `eqtl_files_corrected/` - Corrected eQTL files
- `gers/` - Gene expression risk scores
- `parkukb_v2/` - Project files
- `participant/` - Participant data
- `phenotypes/` - Phenotype files
- `polygenic_scores/` - PRS outputs
- `prs_inputs/` - PRS input files
- `prs_results/` - PRS results
- `target_genes/` - Target gene lists
- `target_snps/` - Target SNP lists
- `ukb_genotypes/` - UK Biobank genotypes

**Issue**: Files scattered across many subdirectories without clear organization or job ownership.

### /outputs/ (Current - Organized Approach)

Clean, job-specific organization:

- `extracted_genotypes/` - Job 04 outputs
- `formatted_genotypes/` - Job 05 outputs
- `harmonized_weights/` - Job 06 outputs
- `phenotypes/` - Job 02 outputs

**Strength**: Clear job ownership, predictable paths, easy to track pipeline progress.

---

## Job-by-Job Analysis

### Job 01: Create Analysis Container

**Type**: Local Docker build
**Location**: `jobs/01_create_analysis_container/`
**Output Strategy**: Builds Docker container and uploads to DNAnexus Docker registry
**Files**: No dxapp.json (local-only operation)

**Storage Assessment**:

- Runs locally to build Docker image
- Uploads container asset to DNAnexus
- No data file outputs
- Status: Appropriate for local operation

**Action Required**: None (container build is inherently local)

---

### Job 02: Extract Phenotype Data

**Type**: DNAnexus applet
**Location**: `jobs/02_extract_phenotype_data/`
**dxapp.json**: Yes (`parkukb_v2_extract_phenotypes`)
**Output Strategy**: Uses dx-jobutil-add-output (files go to job's output folder)

**Outputs** (from dxapp.json):

- comprehensive_phenotypes (CSV)
- plink_phenotype (TXT)
- plink_phenotype_incident (TXT)
- covariates_file (TXT)
- summary_statistics (TXT/JSON)
- data_profile (TXT)
- field_manifest (CSV)

**Current Destination**: Files appear in `/outputs/phenotypes/` based on directory listing

**Code Review** (`src/extract_phenotypes.sh:207-237`):

```bash
comprehensive_phenotypes=$(dx upload "${PREFIX}.csv" --brief)
dx-jobutil-add-output comprehensive_phenotypes "$comprehensive_phenotypes" --class=file
```

**Storage Assessment**:

- Uses proper DNAnexus output mechanism
- Files are uploaded and registered as job outputs
- No hardcoded paths (good)
- Relies on --destination flag at submission time

**Issues Identified**:

1. No check for pre-existing files before upload
2. No duplicate file handling
3. Submission script location unclear (need to verify --destination used)

**Action Required**:

1. Find/verify submission script uses `--destination=/outputs/phenotypes/`
2. Add duplicate file detection before upload
3. Add file cleanup logic for failed runs

---

### Job 03: Curate Target Manifests

**Type**: Local R script
**Location**: `jobs/03_curate_target_manifests/`
**Files**: `generate_manifest.R` (runs locally)
**Output Strategy**: Generates manifest CSV, prints upload instructions

**Outputs**:

- `data/final/public/gene_cell_manifest_v1.0.csv` (local file)
- Prints instructions for uploading eQTL files

**Code Review** (`generate_manifest.R:87-92`):

```r
cat("   dx upload scripts/catalog_eqtl_files.sh --destination /scripts/\n\n")
cat("     --destination /data/gers/ \\\n")
```

**Storage Assessment**:

- Runs locally (Framework project)
- Outputs to local `data/final/public/` directory (correct)
- Provides instructions for manual upload
- References `/data/gers/` path (inconsistent with current /outputs/ strategy)

**Issues Identified**:

1. Print instructions reference `/data/gers/` instead of `/outputs/`
2. eQTL files currently in `/analysis_data/eqtl_data/` not uploaded to new location
3. Manifest references file IDs from old location

**Action Required**:

1. Update printed instructions to reference `/outputs/eqtl_data/`
2. Create script to migrate eQTL files from `/analysis_data/eqtl_data/` to `/outputs/eqtl_data/`
3. Update manifest with new file IDs after migration

---

### Job 04: Extract BGEN Regions

**Type**: swiss-army-knife applet (platform tool)
**Location**: `jobs/04_extract_bgen_regions/`
**dxapp.json**: No (uses platform tool)
**Output Strategy**: Uses --destination flag in submission

**Outputs**:

- BGEN files (one per gene-cell combination)

**Code Review** (`scripts/submit_bgen_extraction.R:148`):

```r
sprintf("dx run swiss-army-knife ... --destination='%s/' ...", destination)
```

Default destination: `/outputs/extracted_genotypes/` (from script line 24-26)

**Current Test Output**:

- File: `/outputs/extracted_genotypes/ABCB1_Ast.bgen`
- Job: `job-J409Vk0JzG9F0K37bBy1GGP8`

**Storage Assessment**:

- Clean, organized destination
- Parameterized via script (good)
- Uses current `/outputs/` strategy
- Status: Working correctly

**Issues Identified**:

1. No check for existing BGEN file before extraction
2. Could overwrite files without warning
3. No cleanup of partial extractions on failure

**Action Required**:

1. Add `dx ls` check before extraction
2. Option to skip if file exists (for resume capability)
3. Add extraction tracking CSV to record job IDs and file locations

---

### Job 05: Format Genotypes for PRS

**Type**: DNAnexus applet
**Location**: `jobs/05_format_genotypes_for_prs/`
**dxapp.json**: Yes (`parkukb_v2_format_genotypes`)
**Output Strategy**: Uses --destination flag in submission

**Outputs** (from dxapp.json):

- bed_file (PLINK .bed)
- bim_file (PLINK .bim)
- fam_file (PLINK .fam)
- qc_summary (TXT)
- freq_file (.afreq)
- log_file (LOG)

**Code Review** (`scripts/submit_formatting.R:148`):

```r
sprintf("dx run /jobs/parkukb_v2_format_genotypes ... --destination='%s/' ...", destination)
```

Default destination parameter available (line 17-18)

**Current Test Output**:

- Files in `/outputs/formatted_genotypes/`
- Job: `job-J40BFPjJzG95vfb0ZkPqP6V7`

**Storage Assessment**:

- Organized `/outputs/` destination
- Parameterized via script
- Proper output registration via dxapp.json
- Status: Working correctly

**Issues Identified**:

1. No duplicate file handling
2. Submission script default destination not explicitly documented
3. No automated cleanup of intermediate files

**Action Required**:

1. Verify/set default destination in submission script
2. Add duplicate handling logic
3. Document expected output file count per job

---

### Job 06: Harmonize eQTL Summary Statistics

**Type**: DNAnexus applet
**Location**: `jobs/06_eqtl_harmonization/`
**dxapp.json**: Yes (`parkukb_v2_harmonize_eqtl`)
**Output Strategy**: Uses --destination flag in submission

**Outputs** (from dxapp.json):

- weight_file (harmonized weights for PRS)
- qc_summary (harmonization QC report)

**Code Review** (`scripts/submit_harmonization.R:125`):

```r
sprintf("dx run /jobs/parkukb_v2_harmonize_eqtl ... --destination='%s/' ...", destination)
```

Default destination: `/outputs/harmonized_weights/` (from line 17-19)

**Current Test Output**:

- Files in `/outputs/harmonized_weights/`
- Job: `job-J40F4P0JzG905bGK2Pby7ypf` (test data, SUCCESS)

**Storage Assessment**:

- Clean `/outputs/` destination
- Parameterized submission
- Working with inline R script approach
- Status: Working correctly

**Issues Identified**:

1. No duplicate file handling
2. eQTL input files referenced from old `/analysis_data/eqtl_data/` location
3. No validation that input eQTL file matches expected gene-cell combination

**Action Required**:

1. Add duplicate handling
2. Migrate eQTL files to new location
3. Add input validation (gene name in filename matches parameter)

---

## Summary of Issues

### Critical Issues

1. **eQTL File Location Mismatch**: Manifest references files in `/analysis_data/eqtl_data/` but pipeline should use organized `/outputs/eqtl_data/` or `/data/eqtl_summary_statistics/`

2. **No Duplicate File Handling**: None of Jobs 02-06 check for existing files before writing, risking silent overwrites

3. **No Cleanup Strategy**: No documented approach for removing duplicate/failed job outputs

### Moderate Issues

4. **Inconsistent Path References**: Job 03 prints instructions referencing `/data/gers/` while current pipeline uses `/outputs/`

5. **No Extraction Tracking**: Jobs 04-06 don't maintain a tracking file of completed extractions/processing

6. **Missing Robustness**: Jobs fail if duplicate files exist (no --force or --skip-existing flags)

---

## Recommended Data Storage Strategy

### Standardized Directory Structure

```
/data/                          # Input data (stable, versioned)
  eqtl_summary_statistics/      # eQTL files (935 gene-cell combinations)
  manifests/                    # Gene-cell manifests
  reference/                    # Reference files (genome builds, etc.)

/outputs/                       # Pipeline outputs (by job)
  phenotypes/                   # Job 02 outputs
  extracted_genotypes/          # Job 04 outputs (BGEN files)
  formatted_genotypes/          # Job 05 outputs (PLINK files)
  harmonized_weights/           # Job 06 outputs (weight files)
  prs_scores/                   # Future: Jobs 07-09 outputs
  validation/                   # Future: Job 10 outputs
  reports/                      # Future: Jobs 11-12 outputs

/tracking/                      # Job tracking and logs
  extraction_log.csv            # Job 04 tracking
  formatting_log.csv            # Job 05 tracking
  harmonization_log.csv         # Job 06 tracking

/archive/                       # Archived/deprecated data
  analysis_data_2025-10-26/     # Old scattered structure
```

### File Naming Conventions

**Genotype files** (Jobs 04-05):

- Pattern: `{GENE}_{CELL}.{ext}`
- Example: `ABCB1_Ast.bgen`, `APOE_Mon.bed`

**Weight files** (Job 06):

- Pattern: `{GENE}_{CELL}_weights.txt`
- Example: `ABCB1_Ast_weights.txt`

**QC files**:

- Pattern: `{GENE}_{CELL}_qc_summary.txt`
- Example: `ABCB1_Ast_qc_summary.txt`

**Tracking files**:

- Pattern: `{job_name}_tracking_{date}.csv`
- Example: `extraction_tracking_20251028.csv`

---

## Recommended Actions

### Priority 1: Immediate (Before Production)

1. **Migrate eQTL Files**:
   ```bash
   # Create organized eQTL directory
   dx mkdir -p /data/eqtl_summary_statistics/

   # Copy files from old location
   dx cp -r /analysis_data/eqtl_data/* /data/eqtl_summary_statistics/

   # Update manifest with new file IDs
   # (Requires re-running Job 03 with updated paths)
   ```

2. **Add Duplicate File Handling to Job 04**:
   - Check if BGEN file exists before extraction
   - Add `--overwrite` flag to force re-extraction
   - Add `--skip-existing` flag to skip completed files
   - Fail with clear error if file exists and neither flag set

3. **Add Duplicate File Handling to Jobs 05-06**:
   - Same strategy as Job 04
   - Check for all output files (not just primary output)
   - Provide clear error messages

4. **Create Extraction Tracking System**:
   - CSV file: `/tracking/extraction_log.csv`
   - Columns: `gene`, `cell_type`, `chromosome`, `job_id`, `status`, `bgen_file_id`, `submitted_at`, `completed_at`
   - Update after each Job 04 submission
   - Use for monitoring and resume capability

### Priority 2: Soon (This Week)

5. **Update Job 03 Documentation**:
   - Change printed instructions to reference `/data/eqtl_summary_statistics/`
   - Add instructions for creating tracking files
   - Document expected file counts

6. **Archive Old Structure**:
   ```bash
   # Move old structure to archive
   dx mkdir -p /archive/
   dx mv /analysis_data/ /archive/analysis_data_2025-10-26/
   ```

7. **Create Validation Script**:
   - Check all expected output files exist
   - Validate file sizes (not zero-byte)
   - Check for duplicate files
   - Generate report

### Priority 3: Nice to Have (Before Full Production)

8. **Add Resume Capability**:
   - Read tracking log to identify completed jobs
   - Skip combinations already successfully processed
   - Only process new or failed combinations

9. **Add Cleanup Scripts**:
   - Remove duplicate files (keep most recent)
   - Remove failed job outputs
   - Archive completed job outputs after validation

10. **Add Robustness Features**:
    - Retry failed jobs automatically
    - Checksum validation for critical files
    - Atomic file operations (write to temp, then rename)

---

## Duplicate File Handling Implementation

### Detection Strategy

Before creating any output file, check if it exists:

```bash
# Check if file exists
if dx ls /outputs/extracted_genotypes/${GENE}_${CELL}.bgen > /dev/null 2>&1; then
  if [ "$OVERWRITE" = "true" ]; then
    echo "File exists, overwriting due to --overwrite flag"
    dx rm /outputs/extracted_genotypes/${GENE}_${CELL}.bgen
  elif [ "$SKIP_EXISTING" = "true" ]; then
    echo "File exists, skipping due to --skip-existing flag"
    exit 0
  else
    echo "ERROR: File already exists: /outputs/extracted_genotypes/${GENE}_${CELL}.bgen"
    echo "Use --overwrite to replace or --skip-existing to skip"
    exit 1
  fi
fi
```

### Submission Script Updates

Add flags to submission scripts:

```r
# In submit_bgen_extraction.R
make_option("--overwrite", action = "store_true", default = FALSE,
            help = "Overwrite existing output files"),
make_option("--skip-existing", action = "store_true", default = FALSE,
            help = "Skip gene-cell combinations with existing outputs")
```

### Tracking Integration

Update tracking log to record file status:

```r
# Check for existing files before submission
existing <- check_existing_outputs(destination, gene_cell_manifest)
if (nrow(existing) > 0) {
  if (skip_existing) {
    message(sprintf("Skipping %d combinations with existing outputs", nrow(existing)))
    gene_cell_manifest <- gene_cell_manifest[!gene_cell_manifest$combination %in% existing$combination, ]
  } else if (!overwrite) {
    stop(sprintf("%d combinations have existing outputs. Use --overwrite or --skip-existing",
                 nrow(existing)))
  }
}
```

---

## Migration Plan

### Phase 1: Setup New Structure (1 hour)

1. Create `/data/` and `/tracking/` directories
2. Create tracking log templates
3. Update Job 03 to reference new paths

### Phase 2: Migrate eQTL Files (2-3 hours)

1. Copy files from `/analysis_data/eqtl_data/` to `/data/eqtl_summary_statistics/`
2. Re-run Job 03 to generate updated manifest with new file IDs
3. Upload new manifest to local `data/final/public/`
4. Validate all 935 eQTL files migrated correctly

### Phase 3: Update Jobs 04-06 (3-4 hours)

1. Add duplicate file detection to Job 04 submission script
2. Add duplicate file detection to Job 05 submission script
3. Add duplicate file detection to Job 06 submission script
4. Test with ABCB1_Ast example
5. Verify error messages and flag behavior

### Phase 4: Cleanup (1 hour)

1. Archive `/analysis_data/` to `/archive/analysis_data_2025-10-26/`
2. Document new structure in project README
3. Update job documentation with new paths

**Total Estimated Time**: 7-9 hours

---

## Testing Plan

### Test 1: Duplicate Detection

1. Submit Job 04 for ABCB1_Ast (already exists)
2. Verify error message appears
3. Submit with `--overwrite`, verify success
4. Submit with `--skip-existing`, verify skipped

### Test 2: Resume Capability

1. Submit 10 gene-cell combinations
2. Cancel after 5 complete
3. Re-submit same batch with `--skip-existing`
4. Verify only 5 new jobs submitted

### Test 3: Migration Validation

1. Count files in old location: `dx ls /analysis_data/eqtl_data/ | wc -l`
2. Count files in new location: `dx ls /data/eqtl_summary_statistics/ | wc -l`
3. Verify counts match (935 expected)
4. Spot-check 10 random files for integrity

---

## Conclusion

**Current State**: Jobs 04-06 use organized `/outputs/` structure but lack duplicate handling and robustness features. eQTL input files are in legacy `/analysis_data/` location.

**Target State**: All jobs use consistent `/data/` for inputs and `/outputs/` for job-specific outputs, with duplicate detection, tracking logs, and resume capability.

**Priority**: Migrate eQTL files and add duplicate handling before scaling to full 935 gene-cell combinations.

**Risk**: Without duplicate handling, production run could silently overwrite files or fail partway through, requiring manual cleanup.

**Recommendation**: Implement Priority 1 actions (4-6 hours work) before proceeding to full production.
