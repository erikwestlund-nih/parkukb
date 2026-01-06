# Acceptance Criteria: Job 04 Extract BGEN Regions

**Version:** 3.0 (SAK-Based Extraction Only)
**Status:** Draft
**Date:** 2025-10-27

---

## Scope

**Job 04** extracts genotype regions from UK Biobank BGEN files using swiss-army-knife's bgenix tool. Extracted BGEN files are saved permanently to the platform for reuse by downstream jobs.

**Job 04 deliverables:** Per-gene BGEN files with genomic windows

**Out of scope:** Format conversions (PLINK, text files), allele harmonization, weight file creation - these are handled by Job 05.

---

## Critical Requirements

### 1. BGEN Region Extraction

**Must extract per-gene BGEN files:**

- **Tool:** swiss-army-knife with bgenix (no custom applet needed)
- **Input:** UK Biobank imputed genotypes at `/Bulk/Imputation/UKB imputation from genotype/ukb22828_c{CHR}_b0_v3.bgen`
- **Window:** gene_start - 500kb to gene_end + 500kb (as specified in manifest)
- **Output location:** `/outputs/extracted_genotypes/chr{CHR}/{gene}_{cell}.bgen`
- **Index required:** .bgi index file must be provided to swiss-army-knife
- **Command pattern:** `bgenix -g {input}.bgen -incl-range {CHR}:{start}-{end} > {output}.bgen`

**Per-gene outputs:**

- Single BGEN file per gene-cell combination
- Valid BGEN v1.2 format
- Non-zero file size (empty extractions indicate extraction failure)
- Matches chromosome and genomic coordinates from manifest

### 2. Extraction QC Summaries

**Per-chromosome QC file:**

- **Location:** `/outputs/extracted_genotypes/chr{CHR}/extraction_summary.txt`
- **Must include:**
  - Total combinations attempted
  - Successful extractions count (non-zero file size)
  - Failed extractions with reasons
  - File sizes per combination
  - Genomic windows per combination

**Per-gene QC metrics:**

- **Location:** `/outputs/extracted_genotypes/chr{CHR}/qc/{gene}_{cell}_extraction_qc.txt`
- **Must include:**
  - Gene name, cell type, chromosome
  - Genomic window (chr:start-end)
  - BGEN file path
  - File size (bytes)
  - Extraction status (SUCCESS/FAILED)
  - Error message (if failed)

### 3. Validation Checks

**Basic validation for each extraction:**

- File exists at expected output path
- File size >0 bytes (reject empty files)
- Log warning if file size <100 KB or >500 MB (unexpected sizes)
- Genomic coordinates match manifest specifications

**Note:** Detailed SNP-level validation (SNP counts, variant IDs, allele codes) is deferred to Job 05.

### 4. Error Handling

**Must handle extraction failures gracefully:**

- **Missing .bgi index:** Fail entire job with clear error message (index required for region extraction)
- **Invalid coordinates:** Skip combination, log to failed_extractions.txt, continue processing
- **BGEN file not found:** Fail entire job (indicates platform/path issue)
- **Zero-byte output:** Mark as failed in QC summary, continue processing other genes
- **swiss-army-knife failure:** Log error details, continue processing

**Recovery mechanisms:**

- Process all combinations even if some fail
- Generate QC summaries for both successes and failures
- Create failed_extractions.txt listing all failures with reasons

### 5. Test Mode Validation (chr19)

**Test with 33 gene-cell combinations:**

- 3 genes: APOE, AKT2, KEAP1
- 11 cell types (all immune cell types from manifest)
- Total: 33 combinations

**Success criteria:**

- All 33 BGEN files created
- All 33 files have non-zero size
- QC summary reports 33 successful, 0 failed
- Total runtime <30 minutes
- Total cost <£0.10

### 6. Production Mode Acceptance

**Full-scale extraction:**

- All genes across all chromosomes
- Estimated 935 total gene-cell combinations
- Success rate >95% (some gene-cell combinations may have no variants in window)

**Performance requirements:**

- Parallelized by chromosome (22 jobs)
- Runtime <2 hours per chromosome
- Total cost <£1.00 for all chromosomes
- Outputs saved permanently to `/outputs/extracted_genotypes/`

---

## Deferred to Job 05

The following requirements are **out of scope** for Job 04 and will be handled by Job 05:

**Format conversions:**
- PLINK binary format (.bed/.bim/.fam)
- PRSice2 format preparation
- LDpred2 variant files
- Text-based variant lists

**SNP-level QC:**
- SNP ID standardization (chr:pos:ref:alt)
- SNP count validation
- MAF distribution
- Hardy-Weinberg equilibrium
- Missing genotype rates

**Weight file preparation:**
- eQTL data integration
- Allele harmonization
- Effect size/SE/p-value extraction
- Weight file templates

---

## Success Criteria Summary

Job 04 is considered **production ready** when:

1. swiss-army-knife successfully extracts BGEN regions for test genes (chr19)
2. All 33 test combinations produce non-zero BGEN files
3. QC summaries accurately report extraction status
4. Failed extractions are logged with informative error messages
5. Files are saved to permanent platform location
6. Process is cost-effective (<£0.10 for test, <£1.00 for production)

**Current Status:** In development

**Pipeline:**

- Job 04 (this job): Extract BGEN regions using swiss-army-knife → In development
- Job 05 (next): Format genotypes for PRS methods → To be implemented
- Job 06 (next): eQTL harmonization → To be implemented
- Jobs 07-10: Run PRS methods → Waiting for Jobs 04-06

---

## Implementation Notes

**swiss-army-knife usage:**

```bash
dx run swiss-army-knife \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c19_b0_v3.bgen" \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c19_b0_v3.bgen.bgi" \
  -icmd="bgenix -g ukb22828_c19_b0_v3.bgen -incl-range 19:45409011-45512650 > apoe_ast.bgen" \
  --destination="/outputs/extracted_genotypes/chr19/" \
  --instance-type=mem1_ssd2_v2_x8 \
  --name="extract_APOE_Ast"
```

**Key considerations:**

- Must provide both .bgen and .bgi files as inputs
- Output redirection (>) writes to swiss-army-knife's output directory
- Instance type mem1_ssd2_v2_x8 provides sufficient disk space for extractions
- One swiss-army-knife job per gene-cell combination
- No custom applet needed - swiss-army-knife provides bgenix

---

## Verification Plan

### Pre-Deployment

1. Test swiss-army-knife command manually with APOE gene
2. Verify extracted BGEN file is valid and non-zero
3. Confirm output saved to correct platform location
4. Validate QC summary generation

### Post-Deployment (Test Run)

1. Submit chr19 extraction for 33 combinations
2. Verify all 33 BGEN files created
3. Check file sizes are reasonable (>0, <500 MB)
4. Inspect extraction_summary.txt for completeness
5. Validate cost and runtime

### Post-Deployment (Production Run)

1. Submit all chromosomes in parallel
2. Monitor success rate (expect >95%)
3. Spot check 10 random extractions
4. Verify total cost <£1.00
5. Confirm all outputs saved to permanent location

---

## References

**See also:**

- science.md - Scientific rationale for genomic windows
- software.md - Documentation for swiss-army-knife and bgenix
- ../05_format_genotypes_for_prs/docs/acceptance-criteria.md - Format conversion requirements (Job 05)
- ../06_eqtl_harmonization/docs/acceptance-criteria.md - Harmonization requirements (Job 06)
