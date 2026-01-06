# Job 05: Format Genotypes for PRS

**Purpose:** Convert extracted BGEN files to formats required by PRS methods

**Status:** Ready for testing

**Version:** 1.0.0

---

## Overview

This job takes the BGEN files extracted by Job 04 and converts them to formats needed by different PRS methods (PRSice2, LDpred2, Lassosum, PRS-CS).

**Key features:**

- Convert BGEN to PLINK binary format (.bed/.bim/.fam)
- Generate variant lists in method-specific formats
- Perform basic QC (MAF, HWE, missingness)
- Preserve per-gene-cell combination structure

**Inputs:**

- Extracted BGEN files from Job 04 (`/outputs/extracted_genotypes/chr{N}/{gene}_{cell}.bgen`)
- Gene-cell manifest (from Job 03)

**Outputs:**

- PLINK binary files at `/outputs/formatted_genotypes/chr{N}/{gene}_{cell}/`
- Per-method variant lists
- QC summary files

**Scale:**

- One processing job per gene-cell combination
- ~935 total jobs across all chromosomes
- Estimated cost: ~£2-3 total
- Runtime: <10 minutes per combination

---

## Implementation Approach

**Option 1: Platform Applet**
- Custom applet using analysis container (has plink2, qctool, etc.)
- Reads extracted BGEN files
- Converts to required formats
- Generates QC summaries

**Option 2: Local Processing**
- Download extracted BGENs to local machine
- Process with local tools
- Upload formatted results

**Recommended:** Option 1 (platform applet) - keeps data on platform, leverages Job 01 container

---

## Quick Start

**Prerequisites:**
- Job 04 extraction complete (BGEN files available)
- Virtual environment activated: `source .venv/bin/activate`

**Deploy applet:**
```bash
./scripts/job-05/deploy.sh
```

**Test with single combination:**
```bash
./scripts/job-05/run_single_job.sh
```

**Run chr19 test (33 combinations):**
```bash
./scripts/job-05/run_all_jobs.sh --chromosome 19 --test
```

**Run full production (after chr19 validation):**
```bash
./scripts/job-05/run_all_jobs.sh --chromosome all
```

---

## Format Requirements by Method

### PRSice2

- PLINK binary format (.bed/.bim/.fam)
- Standard variant IDs (chr:pos or rsID)

### LDpred2

- PLINK binary format
- Variant IDs matching eQTL data

### Lassosum

- PLINK binary format
- Consistent SNP IDs across all files

### PRS-CS

- PLINK binary format or BGEN
- REF/ALT alleles documented

---

## QC Criteria

Per-variant filters:

- MAF > 0.01 (1%)
- HWE p-value > 1e-6
- Missingness < 0.05 (5%)
- Retain multi-allelic SNPs (don't collapse)

---

## Files

### Applet Files

- `dxapp.json` - DNAnexus applet specification
- `src/format_genotypes.sh` - Main processing script (plink2 conversion)
- `scripts/submit_formatting.R` - Batch job submission script

### Submission Scripts

- `scripts/job-05/deploy.sh` - Deploy applet to platform
- `scripts/job-05/run_single_job.sh` - Test single combination
- `scripts/job-05/run_all_jobs.sh --chromosome 19 --test` - Test chr19 (33 jobs)
- `scripts/job-05/run_all_jobs.sh --chromosome all` - Production run (935 jobs)
- `scripts/job-05/README.md` - Submission documentation

---

## What's Different from v1

**v1 Approach:**
- Combined extraction + formatting in one job
- Attempted to handle all methods in single step

**v2 Approach:**
- Separate extraction (Job 04) from formatting (Job 05)
- Reuses extracted BGEN files (saved permanently)
- Method-agnostic formatting (just PLINK binary)
- Proper QC implementation

---

## Implementation Status

- [x] Acceptance criteria defined
- [x] Applet structure created (dxapp.json)
- [x] Format conversion code written (plink2)
- [x] QC checks implemented
- [x] Submission scripts created
- [x] Clean submission structure (scripts/job-05/)
- [ ] Deploy applet to platform
- [ ] Test with chr19 extracted files
- [ ] Run full production

---

## References

**See also:**

- science.md - Scientific rationale for QC thresholds
- software.md - Documentation for plink2, qctool, bgenix
- acceptance-criteria.md - Success criteria for this job
- ../04_extract_bgen_regions/ - BGEN extraction job
- ../06_eqtl_harmonization/ - Harmonization job

### Tools

- plink2: https://www.cog-genomics.org/plink/2.0/
- qctool: https://www.well.ox.ac.uk/~gav/qctool_v2/
- BGEN format: https://www.well.ox.ac.uk/~gav/bgen_format/
