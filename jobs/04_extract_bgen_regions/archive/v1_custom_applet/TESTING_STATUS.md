# Testing Status: Job 04 Extract and Format Genotypes

**Date:** 2025-10-27
**Status:** Script generation validated, ready for DNAnexus testing

---

## Completed Tasks

### 1. Fixed sprintf Syntax Errors

**Issue:** build_extraction_commands.R:141 and lines 161-168 had extra arguments in sprintf calls causing R error "too many arguments"

**Fix:** Consolidated multi-line sprintf calls into single-line calls

**Files changed:**
- jobs/04_extract_and_format_genotypes/src/build_extraction_commands.R:141-142
- jobs/04_extract_and_format_genotypes/src/build_extraction_commands.R:161-162

**Verification:**
```bash
Rscript jobs/04_extract_and_format_genotypes/src/build_extraction_commands.R \
  data/final/public/gene_cell_manifest_v1.0.csv 19
```

Result: Successfully generates valid bash script for all 33 chr19 combinations

### 2. Documented Implementation Gaps

**Updated:** IMPLEMENTATION_STATUS.md with honest assessment

**Status changed to:** PARTIAL - Extraction and basic format conversion only

**Added section:** "Critical Gaps vs. Acceptance Criteria" detailing:
- What IS implemented (extraction, basic formatting, minimal validation)
- What is NOT implemented (allele harmonization, weight file population, complete QC)
- Consequences (outputs NOT PRS-ready)
- Recommended path forward (3 options)

---

## Validation Results

### Script Generation Test

**Command:**
```bash
Rscript jobs/04_extract_and_format_genotypes/src/build_extraction_commands.R \
  data/final/public/gene_cell_manifest_v1.0.csv 19
```

**Output:** Valid bash script with:
- 33 gene-cell combinations (AKT2, APOE, KEAP1 across 11 cell types)
- 6-step pipeline per combination:
  1. bgenix extraction
  2. Sample file generation
  3. PRSice2 format preparation
  4. PLINK conversion with chr:pos:ref:alt SNP IDs
  5. Variant information extraction
  6. Placeholder weight file creation
- Error handling and validation checks
- QC summary generation

**Genes on chr19:**
- AKT2 (11 cell types)
- APOE (11 cell types)
- KEAP1 (11 cell types)
- Total: 33 combinations

---

## Ready for Testing

### Prerequisites

1. Manifest file uploaded to DNAnexus:
   - File ID: file-J3z6830JzG9G5BxzZ3Jqq1Pk
   - Location: data/final/public/gene_cell_manifest_v1.0.csv

2. Python venv with dx-toolkit:
   - Path: /Users/erikwestlund/code/parkukb_v2/.venv
   - Activation: `source .venv/bin/activate`

### Test Run (chr19 only)

**Submit:**
```bash
source .venv/bin/activate
Rscript jobs/04_extract_and_format_genotypes/scripts/submit_genotype_jobs.R --test
```

**Expected output:**
- 1 job submitted (chr19)
- 33 combinations processed
- Cost: ~£0.02
- Runtime: ~6-7 minutes

**Monitor:**
```bash
bash jobs/04_extract_and_format_genotypes/scripts/monitor_genotype_jobs.sh \
  genotype_extraction_submission_*.csv
```

### What This Test Will Validate

**Working:**
- BGEN extraction with bgenix
- PLINK conversion with standardized SNP IDs
- Sample file generation
- Basic directory structure creation
- File existence validation
- SNP count warnings

**NOT tested (not implemented):**
- Allele harmonization
- Strand flipping
- Weight file population with eQTL data
- Complete QC metrics (MAF, HWE, etc.)
- Multi-allelic SNP handling

---

## Current Scope Limitations

**This implementation provides:**
- Genotype extraction from UKBB BGEN files
- Basic format conversion (BGEN → PLINK, sample files)
- Standardized SNP IDs (chr:pos:ref:alt format)
- Minimal QC (file sizes, SNP counts)

**This implementation does NOT provide:**
- PRS-ready weight files (templates only)
- Allele harmonization with eQTL data
- Complete QC metrics required by acceptance criteria
- Proper LDpred2 RDS format

**Path forward:** Decision needed on whether to:
1. Accept current scope as Job 04, create Job 05 for harmonization (RECOMMENDED)
2. Complete full harmonization in Job 04 (~8-16 hours additional work)
3. Revise acceptance criteria to match current scope

---

## Next Steps

1. Review IMPLEMENTATION_STATUS.md and decide on scope
2. If accepting current scope, proceed with chr19 test
3. Validate extracted genotypes and converted PLINK files
4. Inspect QC summaries for any issues
5. If test succeeds, consider production run (all 22 chromosomes)

---

## References

**Documentation:**
- IMPLEMENTATION_STATUS.md - Current implementation status
- CONSOLIDATION_SUMMARY.md - How we got here (5 dirs → 1)
- docs/acceptance-criteria.md - Original requirements
- docs/issues.md - v1 bugs this was meant to fix

**Proof of concept:**
- Job: job-J3zBbx0JzG99BZp05Zf5j56b (APOE extraction)
- Status: SUCCESS
- Runtime: 6:50
- Cost: £0.02
- Validated: swiss-army-knife approach works

**Key files:**
- src/build_extraction_commands.R - Script generator (FIXED)
- scripts/submit_genotype_jobs.R - Job submission
- scripts/monitor_genotype_jobs.sh - Job monitoring
