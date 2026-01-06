# Job 04: Extract BGEN Regions

**Purpose:** Extract genomic regions from UK Biobank BGEN files using swiss-army-knife and bgenix

**Status:** In development

**Version:** 2.0 (swiss-army-knife based)

---

## Overview

This job extracts genotype regions for each gene-cell combination from UK Biobank imputed genotype BGEN files. Unlike the previous implementation that attempted to build a custom applet, this version uses swiss-army-knife (a DNAnexus platform tool with built-in bgenix) to extract regions directly.

**Key features:**

- Extract once, save permanently to platform storage
- No custom applet needed - uses swiss-army-knife directly
- Minimal dependencies (only bgenix, which is built into swiss-army-knife)
- Clean separation of concerns: extraction (Job 04) → formatting (Job 05) → harmonization (Job 06)

**Inputs:**

- Gene-cell manifest (from Job 03)
- UK Biobank BGEN files (`/Bulk/Imputation/UKB imputation from genotype/`)

**Outputs:**

- Per-gene BGEN files at `/outputs/extracted_genotypes/chr{N}/{gene}_{cell}.bgen`
- Submission logs tracking job IDs and status

**Scale:**

- One swiss-army-knife job per gene-cell combination
- ~935 total jobs across all chromosomes
- Estimated cost: <$1.00 total
- Runtime: <30 minutes for chr19 test, <2 hours per chromosome in production

---

## Quick Start

### Test Run (chr19 - 33 combinations)

```bash
cd jobs/04_extract_bgen_regions

# Dry run to see commands
Rscript scripts/submit_bgen_extraction.R --chromosome 19 --test --dry-run

# Submit test jobs
Rscript scripts/submit_bgen_extraction.R --chromosome 19 --test

# Monitor progress
./scripts/monitor_extraction.sh
```

### Production Run (all chromosomes)

```bash
# Extract single chromosome
Rscript scripts/submit_bgen_extraction.R --chromosome 7

# Extract all chromosomes
Rscript scripts/submit_bgen_extraction.R --chromosome all

# Monitor progress
./scripts/monitor_extraction.sh bgen_extraction_submission_20251027_123456.csv
```

---

## Implementation

**Approach:**

Job 04 submits one swiss-army-knife job per gene-cell combination. Each job:

1. Receives UK Biobank BGEN file and index (.bgi) as inputs
2. Uses bgenix to extract genomic window (gene_start - 500kb to gene_end + 500kb)
3. Validates extraction (checks file exists and is non-zero)
4. Generates per-combination QC file
5. Saves extracted BGEN file and QC file to `/outputs/extracted_genotypes/chr{N}/`

**No custom applet required** - the submission script handles all job submission.

**QC and Validation:**

Each swiss-army-knife job generates a QC file with:
- Gene name, cell type, chromosome
- Genomic window
- Full platform path to BGEN file
- File size (bytes)
- Extraction status (SUCCESS/FAILED)
- Size warnings if file is <100 KB or >500 MB
- Timestamp

**Size Thresholds:**
- Files <100 KB trigger WARNING (may indicate no variants extracted)
- Files >500 MB trigger WARNING (unexpectedly large, possible issue)
- Warnings logged to both stdout and QC file

After all jobs complete, run `aggregate_extraction_qc.R` to:
- Collect all QC files
- Generate `extraction_summary.txt` per chromosome
- Create `failed_extractions.txt` if any failures occurred
- Upload summaries to platform

---

## What's Different from v1

**Job 04 Critical Bugs:**

- Shell wrapper never executed main function - jobs terminated immediately
- R script only filtered eQTL summary statistics instead of extracting UKBB genotypes
- Recycled summary stats rather than actual genotype data
- Chromosome harmonization incomplete - missed variants
- No detection of download/extraction failures

**Job 05 Critical Bugs:**

- Fabricated A1/A2 alleles as "A"/"G" when REF/ALT missing
- Standard error computation using abs(beta)/abs(qnorm(p/2)) failed for extreme p-values
- SNP IDs defaulted to chr:pos format - mismatched with UKBB chr:pos:ref:alt format
- Multi-allelic SNPs collapsed - lost allele-specific effects
- No allele harmonization or strand checking

**Impact:** Pipeline produced PRS scores from summary statistics instead of genotypes, with corrupted allele codes.

---

## What v2 Does

**Job 04 Workflow:**

1. Read gene-cell manifest with genomic windows
2. For each gene-cell combination:
   - Submit swiss-army-knife job
   - Extract genomic window from UKBB BGEN file
   - Validate extraction (file exists, non-zero size)
   - Generate QC file with extraction metrics
   - Save BGEN file to platform storage
3. Aggregate QC files into summary reports

**Key Improvements:**

- Uses swiss-army-knife (proven to work for Dispensed Database access)
- Per-combination jobs (simple, parallelizable, easy to retry)
- Comprehensive QC tracking for every extraction
- Failed extractions logged with error details
- Extracted BGEN files saved permanently for reuse

---

## Technical Details

### Dispensed Database Access

**Challenge:** UKBB BGEN files are 183 GB per chromosome, stored in Dispensed Database at:
```
/Bulk/Imputation/UKB imputation from genotype/ukb22828_c{CHR}_b0_v3.bgen
```

**Solution Tested:**

- dxFUSE: DOES NOT WORK (only mounts job workspace, not Dispensed Database)
- plink2 file IDs: DOES NOT WORK (cross-project access failed)
- swiss-army-knife: WORKS (tested successfully with APOE extraction)

**Successful Test:**
```bash
dx run swiss-army-knife \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c19_b0_v3.bgen" \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c19_b0_v3.bgen.bgi" \
  -icmd='bgenix -g ukb22828_c19_b0_v3.bgen -incl-range 19:45409011-45512650 > apoe_window.bgen' \
  --instance-type=mem1_ssd2_v2_x8
```

**Result:** 131M extracted file from 183 GB source, 6:50 runtime, £0.02 cost, 0 egress.

### Job Parallelization

**Gene Distribution:**
```
11 genes on chr6, chr5
8 genes on chr7
6 genes on chr1, chr3, chr4
4 genes on chrX, chr11, chr12, chr22
3 genes on chr14, chr19
2 genes on chr2, chr10, chr17, chr18, chr20
1 gene on chr8, chr13, chr15, chr16, chr21
```

**Efficiency:** Each gene-cell combination is extracted independently in parallel. swiss-army-knife handles BGEN access internally without downloading full 183GB files.

### Instance Sizing

**mem1_ssd2_v2_x8:**
- 600 GB SSD (sufficient for 183 GB BGEN + extraction outputs)
- 8 cores
- ~£0.02 per 6-7 minute job

---

## Files

### Core Scripts

**scripts/submit_bgen_extraction.R**

Main submission script for BGEN extraction jobs.

Features:
- Test mode: chr19, APOE/AKT2/KEAP1 only (33 combinations)
- Production mode: All chromosomes and genes (~935 combinations)
- Per-combination job submission
- Embedded QC validation in each extraction
- Dry-run mode for testing
- Submission logging

Options:
- `--chromosome`: Chromosome to process (1-22, X, Y, or 'all')
- `--test`: Filter to test genes only (APOE, AKT2, KEAP1)
- `--dry-run`: Print commands without submitting
- `--manifest`: Path to gene-cell manifest
- `--destination`: DNAnexus output path
- `--instance-type`: Instance type for jobs

**scripts/aggregate_extraction_qc.R**

Post-processing script to aggregate QC files and generate summaries.

Features:
- Downloads all QC files from platform
- Generates `extraction_summary.txt` per chromosome
- Creates `failed_extractions.txt` for any failures
- Calculates total data size and success rates

**scripts/monitor_extraction.sh**

Real-time job monitoring (inherited from archive).

Displays:
- Job status counts (done/running/waiting/failed)
- Progress percentage
- Failed job details

**scripts/submit_test.sh**

Convenience wrapper for chr19 test (dry-run mode).

---

## Output Structure

### Per Chromosome on DNAnexus

```
/outputs/extracted_genotypes/
  chr1/
    GENE1_CELL1.bgen
    GENE1_CELL2.bgen
    ...
    qc/
      GENE1_CELL1_extraction_qc.txt
      GENE1_CELL2_extraction_qc.txt
      ...
    extraction_summary.txt
    failed_extractions.txt (if any failures)
  chr19/
    APOE_Ast.bgen
    APOE_Microglia.bgen
    ...
    qc/
      APOE_Ast_extraction_qc.txt
      APOE_Microglia_extraction_qc.txt
      ...
    extraction_summary.txt
    failed_extractions.txt (if any failures)
```

### Local Working Directory (Temporary)

```
data/in_progress/private/extraction_qc/
  chr19/
    extraction_summary.txt (uploaded to platform)
    failed_extractions.txt (uploaded to platform, if any failures)
```

### Per-Combination QC File Example

**Successful extraction (normal size):**
```
Gene: APOE
Cell_Type: Ast
Chromosome: 19
Genomic_Window: 19:45411941-45512650
BGEN_File: /outputs/extracted_genotypes/chr19/APOE_Ast.bgen
File_Size_Bytes: 135266304
Extraction_Status: SUCCESS
Timestamp: 2025-10-27T14:23:15Z
```

**Successful extraction (with size warning):**
```
Gene: DRD1
Cell_Type: Microglia
Chromosome: 5
Genomic_Window: 5:174840000-174900000
BGEN_File: /outputs/extracted_genotypes/chr5/DRD1_Microglia.bgen
File_Size_Bytes: 45678
Extraction_Status: SUCCESS
WARNING: File size unexpectedly small (<100 KB): 45678 bytes
Timestamp: 2025-10-27T14:25:30Z
```

**Failed extraction:**
```
Gene: TEST_GENE
Cell_Type: Ast
Chromosome: 1
Genomic_Window: 1:1000000-2000000
BGEN_File: /outputs/extracted_genotypes/chr1/TEST_GENE_Ast.bgen
Extraction_Status: FAILED
Error: Extraction returned status 1 or file is empty
Timestamp: 2025-10-27T14:26:45Z
```

### Extraction Summary Example

```
================================================================
Chromosome 19 Extraction Summary
================================================================

Generated: 2025-10-27 14:30:00
Chromosome: 19

Extraction Results:

  Total combinations attempted: 33
  Successful extractions: 33
  Failed extractions: 0

Successful Extractions:

  APOE_Ast:
    Window: 19:45411941-45512650
    File: APOE_Ast.bgen
    Size: 135266304 bytes (129.00 MB)

  APOE_Microglia:
    Window: 19:45411941-45512650
    File: APOE_Microglia.bgen
    Size: 135266304 bytes (129.00 MB)

  ... (31 more)

Total extracted data size: 4257.00 MB (4.16 GB)

================================================================
```

---

## Cost Tracking

### Per Chromosome Job

- Instance: mem1_ssd2_v2_x8
- Runtime: ~6-7 minutes
- Cost: £0.02

### Test Run

- Jobs: 1 (chr19 only)
- Cost: £0.02
- Genes tested: 3 (APOE, etc.)

### Production Run

- Jobs: 22 (all chromosomes)
- Cost: £0.44
- All 935 gene-cell combinations

### Budget Comparison

- Job 02 (phenotypes): £0.15
- Job 03 (manifest): Local (£0)
- Job 04 (extraction + formatting): £0.44
- Jobs 05-09 (PRS methods): ~£14 per method (Jobs 06-09)
- Total pipeline: ~£56-60 for all methods

**v1 Cost:** Would have been £3.93 + £3.93 = £7.86 for 935 + 935 jobs
**v2 Cost:** £0.44 for 22 jobs (94% reduction!)

---

## Troubleshooting

### Job Failures

**Check job log:**

```bash
dx describe job-XXX
dx watch job-XXX
```

**Common issues:**

- Insufficient disk space (already using mem1_ssd2_v2_x8 with 600 GB)
- BGEN path incorrect (should be /Bulk/Imputation/UKB imputation from genotype/)
- Index file missing (should include .bgi file in inputs)

### No SNPs Extracted

**Possible causes:**

1. Chromosome format mismatch (chr1 vs 1 vs 01)
2. Coordinates outside chromosome bounds
3. Wrong genome build (manifest is hg19)

**Solutions:**

- Check manifest chromosome format matches UKBB (numeric only, no "chr" prefix)
- Verify window coordinates are within chromosome
- Confirm genome build is hg19

### Allele Harmonization Issues

**Check QC summary for:**

- Low harmonization rate (< 95%)
- Excessive strand flips (> 20%)
- Many unresolved SNPs

**Solutions:**

- Verify eQTL data has REF/ALT alleles
- Check for coordinate system mismatch
- Review palindromic SNP handling

---

## Next Steps

After genotype extraction and formatting completes:

1. **Validate outputs** - Check SNP counts, allele codes, file formats
2. **QC summary notebook** - Aggregate extraction summaries across chromosomes
3. **Job 06-09** - Run PRS methods (PRSice2, LDpred2, Lassosum, PRS-CS) using formatted weight files
4. **Job 10** - Validation suite
5. **Job 11** - Cross-method QC and reporting

---

## References

### Documentation

- Science rationale: `docs/science.md`
- Software details: `docs/software.md`
- Acceptance criteria: `docs/acceptance-criteria.md`
- Known issues: `docs/issues.md`
- Implementation plan: `docs/implementation-plan.md`
- BGEN access testing: `docs/bgen-access-solution.md`

### Tools

- bgenix: https://enkre.net/cgi-bin/code/bgen/doc/trunk/doc/wiki/bgenix.md
- BGEN format: https://www.well.ox.ac.uk/~gav/bgen_format/
- UK Biobank genotypes: https://biobank.ndph.ox.ac.uk/showcase/label.cgi?id=100319
- swiss-army-knife: Platform-provided app for Dispensed Database access
- Allele harmonization: Winkler et al. (2014) Nat Protoc

### Related Jobs

- Job 03: Gene-cell manifest generation
- Job 06-09: PRS method execution
- Job 10-11: Validation and QC
