# Job 06: eQTL Harmonization

**Purpose:** Harmonize eQTL summary statistics with extracted genotypes

**Status:** Implemented

**Version:** 1.0

---

## Overview

This job harmonizes eQTL data with the extracted UK Biobank genotypes, ensuring consistent SNP IDs, allele codes, and effect directions across datasets.

**Key features:**

- Match eQTL SNPs to UKBB genotype variants
- Harmonize REF/ALT alleles
- Handle strand flips and palindromic SNPs
- Generate weight files for PRS methods
- Validate allele frequency concordance

**Inputs:**

- Formatted genotypes from Job 05 (`/outputs/formatted_genotypes/chr{N}/{gene}_{cell}.bim`)
- eQTL summary statistics (DNAnexus file IDs in manifest)
- Gene-cell manifest (from Job 03)

**Outputs:**

- Harmonized weight files: `/outputs/harmonized_weights/chr{N}/{gene}_{cell}_weights.txt`
- Harmonization QC reports: `/outputs/harmonized_weights/chr{N}/{gene}_{cell}_qc_summary.txt`

**Scale:**

- One harmonization job per gene-cell combination
- ~935 total jobs across all chromosomes
- Estimated cost: ~£1-2 total
- Runtime: <5 minutes per combination

---

## Implementation Approach

**Harmonization Steps:**

1. Load eQTL summary statistics for gene-cell combination
2. Load UKBB genotype variant list (.bim file)
3. Match SNPs by position (chr:pos)
4. Compare REF/ALT alleles between datasets
5. Flip strands where necessary
6. Handle palindromic SNPs (A/T, C/G)
7. Validate allele frequency concordance
8. Generate weight file for PRS methods

**Recommended:** R-based processing (can leverage bigsnpr, data.table)

---

## Quick Start

```bash
# 1. Deploy applet
./scripts/job-06/deploy.sh

# 2. Test single combination
./scripts/job-06/run_single_job.sh

# 3. Test chromosome 19
./scripts/job-06/run_all_jobs.sh --chromosome 19 --test

# 4. Run production
./scripts/job-06/run_all_jobs.sh --chromosome all
```

**See:** `scripts/job-06/README.md` for detailed workflow

---

## Harmonization Logic

### SNP Matching

**Match criteria:**

- Chromosome and position must match exactly
- At least one allele pair must match (after strand flip if needed)

### Allele Codes

**Direct match:** REF/ALT in eQTL = REF/ALT in UKBB
- Use eQTL beta as-is

**Strand flip:** REF/ALT in eQTL = complement of UKBB REF/ALT
- Flip allele codes, keep beta

**Allele swap:** REF/ALT in eQTL = ALT/REF in UKBB
- Swap alleles, negate beta

**Palindromic SNPs (A/T or C/G):**
- Use allele frequency to disambiguate
- If AF ~0.5, flag as ambiguous and exclude

### Quality Control

**Per-SNP checks:**

- Allele frequency difference < 0.20 between eQTL and UKBB
- Effect allele clearly identified
- No duplicate SNPs in weight file

---

## Files

### DNAnexus Applet

- `dxapp.json` - Applet specification
- `src/harmonize_eqtl.sh` - Main bash wrapper
- `resources/harmonize_eqtl.R` - R harmonization logic

### Submission Scripts

- `scripts/submit_harmonization.R` - Batch job submission
- Helper scripts in `../../scripts/job-06/`:
  - `deploy.sh` - Deploy applet
  - `run_single_job.sh` - Test single job
  - `run_all_jobs.sh --chromosome 19 --test` - Test chr19
  - `run_all_jobs.sh --chromosome all` - Production run

---

## What's Different from v1

**v1 Critical Bugs:**

- Fabricated A1/A2 alleles when missing
- No strand checking
- SNP ID format mismatches
- Multi-allelic SNPs collapsed

**v2 Approach:**

- Proper allele harmonization with strand flipping
- Palindromic SNP handling
- Allele frequency concordance validation
- Preserve multi-allelic SNPs
- Standardized weight file format

---

## Weight File Format

**Output format for PRS methods:**

```
SNP          CHR  POS       A1  A2  BETA      SE       P
19:45411941  19   45411941  A   G   0.234    0.045   1.2e-7
19:45412058  19   45412058  C   T  -0.156    0.038   4.5e-5
...
```

**Columns:**

- SNP: chr:pos format
- CHR: Chromosome (numeric)
- POS: Position (1-based)
- A1: Effect allele
- A2: Reference allele
- BETA: Effect size
- SE: Standard error
- P: P-value

---

## Implementation Status

All components implemented:

- [x] Harmonization algorithm with strand flipping
- [x] Palindromic SNP handling
- [x] Allele frequency concordance validation
- [x] DNAnexus applet (dxapp.json + bash wrapper)
- [x] R harmonization script with all allele scenarios
- [x] Batch submission script
- [x] Deployment and test helper scripts

**Ready for testing once Job 04-05 complete**

---

## References

**See also:**

- science.md - Scientific rationale for harmonization
- software.md - Documentation for harmonization tools
- acceptance-criteria.md - Success criteria for this job
- ../04_extract_bgen_regions/ - BGEN extraction job
- ../05_format_genotypes_for_prs/ - Format conversion job

### Tools

- bigsnpr: https://privefl.github.io/bigsnpr/
- data.table: https://rdatatable.gitlab.io/data.table/
- Allele harmonization guide: Winkler et al. (2014) Nat Protoc 9:1192-1212

### Related Jobs

- Job 05: Format genotypes for PRS
- Job 07-10: PRS method execution
- Job 11-12: Validation and QC
