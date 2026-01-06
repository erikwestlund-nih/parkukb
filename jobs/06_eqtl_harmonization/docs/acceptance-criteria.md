# Acceptance Criteria: Job 06 eQTL Harmonization

**Version:** 1.0
**Status:** Implemented
**Date:** 2025-10-27

---

## Scope

**Job 06** harmonizes eQTL summary statistics with UK Biobank genotypes, producing weight files for PRS methods.

**Job 06 deliverables:** Harmonized weight files with validated allele codes

**Out of scope:** PRS execution (Jobs 07-10), final validation (Jobs 11-12)

---

## Critical Requirements

### 1. SNP Matching

**Must match eQTL SNPs to UKBB genotypes:**

- **Match by:** Chromosome + position (chr:pos)
- **Input eQTL:** Per gene-cell eQTL summary statistics
- **Input genotypes:** PLINK .bim files from Job 05
- **Match rate:** >80% of eQTL SNPs should match UKBB genotypes

**Matching logic:**

- Chromosome must match exactly
- Position must match exactly (same genome build)
- At least one allele pair must match (with strand flip if needed)

### 2. Allele Harmonization

**Must handle all allele scenarios:**

**Direct match:** eQTL REF/ALT = UKBB REF/ALT
- Action: Keep beta, keep alleles

**Strand flip:** eQTL REF/ALT = complement(UKBB REF/ALT)
- Action: Flip allele codes, keep beta
- Example: eQTL A/T → UKBB T/A (complement)

**Allele swap:** eQTL REF/ALT = UKBB ALT/REF
- Action: Swap alleles, negate beta

**Palindromic SNPs (A/T or C/G):**
- Use allele frequency to disambiguate
- If AF difference >0.40: likely strand flip
- If AF ~0.5 (within 0.45-0.55): flag as ambiguous, exclude

**No match:** Alleles don't match any scenario
- Action: Exclude SNP, log warning

### 3. Allele Frequency Validation

**Must validate AF concordance:**

- Compare eQTL AF with UKBB AF
- Flag SNPs with |AF_eqtl - AF_ukbb| > 0.20
- Report mean AF difference per gene-cell combination
- Exclude SNPs with very large AF discrepancies (> 0.40)

### 4. Weight File Generation

**Must generate standardized weight files:**

- **Format:** Tab-delimited text
- **Columns:** SNP, CHR, POS, A1 (effect), A2 (ref), BETA, SE, P
- **SNP IDs:** chr:pos format (no rsID)
- **Alleles:** Uppercase A/T/C/G only
- **Output location:** `/outputs/harmonized_weights/chr{CHR}/{gene}_{cell}_weights.txt`

**Weight file requirements:**

- No duplicate SNPs
- All SNPs present in UKBB genotypes
- Alleles match UKBB alleles (after harmonization)
- Effect sizes properly signed (relative to A1)

### 5. Harmonization QC Reports

**Per-gene QC report:**

- **Location:** `/outputs/harmonized_weights/chr{CHR}/{gene}_{cell}_qc_summary.txt`
- **Must include:**
  - Total eQTL SNPs
  - Matched UKBB SNPs
  - Match rate (%)
  - Direct matches
  - Strand flips
  - Allele swaps
  - Palindromic SNPs (ambiguous)
  - Excluded SNPs (no match)
  - Mean AF difference
  - Max AF difference
  - SNPs with AF difference >0.20

### 6. Test Mode Validation (chr19)

**Test with 33 gene-cell combinations:**

- 3 genes: APOE, AKT2, KEAP1
- 11 cell types
- Total: 33 weight files

**Success criteria:**

- All 33 weight files created
- Match rate >80% for each combination
- AF concordance (mean diff <0.10)
- QC reports complete
- No fabricated alleles
- Total runtime <2 hours
- Total cost <£0.30

### 7. Production Mode Acceptance

**Full-scale harmonization:**

- All genes across all chromosomes
- Estimated 935 total gene-cell combinations
- Success rate >95%

**Performance requirements:**

- Runtime <5 minutes per combination
- Total cost <£2.00 for all harmonizations
- Outputs saved permanently to `/outputs/harmonized_weights/`

---

## Critical Bug Fixes from v1

**v1 Fabricated Alleles Bug:**
- v1 set missing A1/A2 to "A"/"G" when REF/ALT unavailable
- v2: Never fabricate alleles; require proper matching

**v1 Strand Issue:**
- v1 did not check strand orientation
- v2: Implement strand flipping for complementary alleles

**v1 SNP ID Mismatch:**
- v1 used chr:pos format, UKBB uses chr:pos:ref:alt
- v2: Standardize to chr:pos for matching

**v1 Multi-allelic Collapse:**
- v1 collapsed multi-allelic SNPs
- v2: Preserve all alleles, handle separately

---

## Success Criteria Summary

Job 06 is considered **production ready** when:

1. Harmonization works for test genes (chr19)
2. All 33 test combinations produce valid weight files
3. Match rate >80% for all combinations
4. Allele frequency concordance validated
5. No fabricated alleles
6. QC reports accurate
7. Process is cost-effective (<£0.30 for test, <£2.00 for production)

**Current Status:** Planning

**Pipeline:**

- Job 04 (complete): Extract BGEN regions
- Job 05 (planning): Format genotypes for PRS
- Job 06 (this job): eQTL harmonization → Planning
- Jobs 07-10: Run PRS methods → Waiting for Jobs 04-06

---

## Implementation Notes

**Harmonization algorithm:**

```r
# Pseudo-code
for each eQTL SNP:
  1. Match by chr:pos to UKBB .bim file
  2. Compare alleles:
     - Direct match? → Keep
     - Complement match? → Flip strand
     - Swap match? → Negate beta
     - Palindromic? → Check AF
     - No match? → Exclude
  3. Validate AF concordance
  4. Write to weight file

# Generate QC summary
```

**Key considerations:**

- Use data.table for fast matching
- Vectorize allele comparisons
- Handle missing AF values
- Log all decisions for audit trail

---

## Verification Plan

### Pre-Deployment

1. Test harmonization algorithm with APOE eQTL data
2. Verify strand flipping works correctly
3. Confirm palindromic SNP handling
4. Validate AF concordance checks

### Post-Deployment (Test Run)

1. Submit chr19 harmonization for 33 combinations
2. Verify all 33 weight files created
3. Check match rates >80%
4. Inspect QC reports for completeness
5. Validate AF concordance
6. Spot check allele codes manually

### Post-Deployment (Production Run)

1. Submit all chromosomes in parallel
2. Monitor success rate (expect >95%)
3. Spot check 10 random harmonizations
4. Verify total cost <£2.00
5. Confirm all outputs saved to permanent location

---

## References

**See also:**

- science.md - Scientific rationale for harmonization methods
- software.md - Documentation for bigsnpr, data.table
- ../04_extract_bgen_regions/docs/acceptance-criteria.md - Extraction requirements
- ../05_format_genotypes_for_prs/docs/acceptance-criteria.md - Format requirements

### Literature

- Winkler et al. (2014) "Quality control and conduct of genome-wide association meta-analyses" Nat Protoc 9:1192-1212
- Neale Lab: https://github.com/Nealelab/UK_Biobank_GWAS (QC pipeline examples)
