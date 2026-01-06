# Acceptance Criteria: Job 05 Format Genotypes for PRS

**Version:** 1.0
**Status:** Draft
**Date:** 2025-10-27

---

## Scope

**Job 05** converts extracted BGEN files from Job 04 into PLINK binary format suitable for all PRS methods.

**Job 05 deliverables:** PLINK binary files (.bed/.bim/.fam) with proper QC

**Out of scope:** eQTL harmonization (Job 06), PRS execution (Jobs 07-10)

---

## Critical Requirements

### 1. Format Conversion

**Must convert BGEN to PLINK binary:**

- **Tool:** plink2 or qctool
- **Input:** BGEN files from `/outputs/extracted_genotypes/chr{CHR}/{gene}_{cell}.bgen`
- **Output location:** `/outputs/formatted_genotypes/chr{CHR}/`
- **Output files:** `{gene}_{cell}.bed`, `{gene}_{cell}.bim`, `{gene}_{cell}.fam`, `{gene}_{cell}_qc_summary.txt`, `{gene}_{cell}.log`

**Per-gene outputs:**

- Valid PLINK binary format
- Variant IDs in chr:pos:ref:alt format
- REF/ALT alleles documented in .bim file
- Sample IDs matching UK Biobank format

### 2. Quality Control

**Per-variant QC filters:**

- **MAF:** > 0.01 (1%)
- **HWE:** p > 1e-6
- **Missingness:** < 0.05 (5%)
- **Multi-allelic SNPs:** Preserve (don't collapse)

**QC summary per gene:**

- **Location:** `/outputs/formatted_genotypes/chr{CHR}/{gene}_{cell}_qc_summary.txt`
- **Must include:**
  - Initial variant count
  - Post-QC variant count
  - Variants removed by each filter
  - MAF distribution
  - Missingness distribution

### 3. Variant ID Standardization

**Enforce consistent variant IDs:**

- **Format:** chr:pos:ref:alt (e.g., 19:45411941:A:G)
- **Chromosome:** Numeric only (no "chr" prefix)
- **Position:** 1-based coordinates
- **Alleles:** A/T/C/G (uppercase)

### 4. Validation Checks

**Basic validation for each conversion:**

- File exists at expected output path
- File sizes match expected ranges (1-500 MB per file)
- .bed/.bim/.fam files all present
- Variant count matches .bim file
- Sample count matches .fam file

### 5. Test Mode Validation (chr19)

**Test with 33 gene-cell combinations:**

- 3 genes: APOE, AKT2, KEAP1
- 11 cell types
- Total: 33 conversions

**Success criteria:**

- All 33 PLINK binary sets created
- All pass QC checks
- Variant counts reasonable (>100 SNPs per gene)
- QC summary reports complete
- Total runtime <2 hours
- Total cost <£0.50

### 6. Production Mode Acceptance

**Full-scale conversion:**

- All genes across all chromosomes
- Estimated 935 total gene-cell combinations
- Success rate >95%

**Performance requirements:**

- Runtime <10 minutes per combination
- Total cost <£3.00 for all conversions
- Outputs saved permanently to `/outputs/formatted_genotypes/`

---

## Success Criteria Summary

Job 05 is considered **production ready** when:

1. PLINK conversion works for test genes (chr19)
2. All 33 test combinations produce valid PLINK files
3. QC filters applied correctly
4. Variant IDs standardized
5. QC summaries accurate
6. Process is cost-effective (<£0.50 for test, <£3.00 for production)

**Current Status:** Planning

**Pipeline:**

- Job 04 (previous): Extract BGEN regions → Complete
- Job 05 (this job): Format genotypes for PRS → Planning
- Job 06 (next): eQTL harmonization → Planning
- Jobs 07-10: Run PRS methods → Waiting for Jobs 04-06

---

## Implementation Notes

**Tool selection:**

```bash
# Option 1: plink2 (fast, direct BGEN->PLINK conversion)
plink2 --bgen {gene}_{cell}.bgen ref-first \
  --sample {sample_file} \
  --maf 0.01 \
  --hwe 1e-6 \
  --geno 0.05 \
  --make-bed \
  --out {gene}_{cell}

# Option 2: qctool (more control over allele codes)
qctool -g {gene}_{cell}.bgen \
  -og {gene}_{cell}.bed \
  -ofiletype binary_ped \
  -incl-snps {qc_pass_variants.txt}
```

**Key considerations:**

- Use analysis container from Job 01 (has all tools)
- Process one gene-cell combination per job
- Parallel execution across combinations
- Save QC summaries for downstream validation

---

## Verification Plan

### Pre-Deployment

1. Test plink2/qctool commands manually with APOE_Ast.bgen from Job 04
2. Verify PLINK files are valid
3. Confirm variant IDs formatted correctly
4. Validate QC summary generation

### Post-Deployment (Test Run)

1. Submit chr19 formatting for 33 combinations
2. Verify all 33 PLINK binary sets created
3. Check variant counts are reasonable
4. Inspect QC summaries for completeness
5. Validate cost and runtime

### Post-Deployment (Production Run)

1. Submit all chromosomes in parallel
2. Monitor success rate (expect >95%)
3. Spot check 10 random conversions
4. Verify total cost <£3.00
5. Confirm all outputs saved to permanent location

---

## References

**See also:**

- science.md - Scientific rationale for QC thresholds
- software.md - Documentation for plink2 and qctool
- ../04_extract_bgen_regions/docs/acceptance-criteria.md - Extraction requirements
- ../06_eqtl_harmonization/docs/acceptance-criteria.md - Harmonization requirements
