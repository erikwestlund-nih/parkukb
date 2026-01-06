# Job 06: eQTL Harmonization - Implementation Guide

## Overview

Job 06 harmonizes eQTL summary statistics with UK Biobank genotypes, ensuring consistent allele coding for downstream PRS methods. This is a **critical QC step** that fixes the v1 allele fabrication bug.

## Status

**Implementation:** COMPLETE
**Testing:** Ready for deployment
**Error Logging:** Enhanced (2025-10-30)

---

## What This Job Does

Takes eQTL summary statistics (BETA, SE, P-values) and UKBB genotype data (.bim + .afreq files) and:

1. **Matches SNPs** by chromosomal position (chr:pos)
2. **Harmonizes alleles** between datasets using proper strand flipping
3. **Handles edge cases:**
   - Strand flips (A→T, C→G)
   - Allele swaps (REF↔ALT, flips beta sign)
   - Palindromic SNPs (A/T, C/G) using allele frequency
4. **Validates** allele frequency concordance
5. **Outputs** standardized weight files for PRS methods

---

## Inputs

### Required Files

1. **eQTL summary statistics** (per gene-cell combination)
   - Format: TSV with columns: `SNP, CHR, BP, A1, A2, BETA, SE, P`
   - Source: Job 03 output (cataloged eQTL files)
   - Location: DNAnexus file IDs from manifest

2. **UKBB genotype .bim file**
   - Format: PLINK .bim (6 columns: CHR, ID, cM, POS, ALT, REF)
   - Source: Job 05 output
   - Location: `/outputs/formatted_genotypes/chr{N}/{gene}_{cell}.bim`

3. **UKBB allele frequency file**
   - Format: PLINK2 .afreq (columns: #CHROM, ID, REF, ALT, ALT_FREQS, OBS_CT)
   - Source: Job 05 output
   - Location: `/outputs/formatted_genotypes/chr{N}/{gene}_{cell}.afreq`

### Parameters

- `gene`: Gene symbol (e.g., "APOE")
- `cell_type`: Cell type (e.g., "Ast")
- `chromosome`: Chromosome number (1-22)
- `af_threshold`: Allele frequency difference threshold (default: 0.20)
- `palindromic_threshold`: Palindromic SNP ambiguity threshold (default: 0.45)

---

## Outputs

### Weight File

**Location:** `/outputs/harmonized_weights/chr{N}/{gene}_{cell}_weights.txt`

**Format:**
```
SNP          CHR  POS       A1  A2  BETA      SE       P
19:45411941  19   45411941  A   G   0.234    0.045   1.2e-7
19:45412058  19   45412058  C   T  -0.156    0.038   4.5e-5
```

**Columns:**
- `SNP`: chr:pos identifier
- `CHR`: Chromosome (numeric)
- `POS`: Position (hg19, 1-based)
- `A1`: Effect allele (harmonized to UKBB ALT)
- `A2`: Reference allele (harmonized to UKBB REF)
- `BETA`: Effect size (sign-corrected if needed)
- `SE`: Standard error
- `P`: P-value

### QC Summary

**Location:** `/outputs/harmonized_weights/chr{N}/{gene}_{cell}_qc_summary.txt`

**Contains:**
- SNP counts at each stage
- Harmonization action breakdown
- Allele frequency concordance statistics
- QC warnings

---

## Harmonization Logic

### Allele Scenarios

The R script handles 6 scenarios:

#### 1. Direct Match
```
eQTL: A1=A, A2=G
UKBB: ALT=A, REF=G
Action: Keep beta as-is
```

#### 2. Allele Swap
```
eQTL: A1=G, A2=A  (reversed)
UKBB: ALT=A, REF=G
Action: Flip to A/G, negate beta
```

#### 3. Strand Flip
```
eQTL: A1=T, A2=C  (complement strand)
UKBB: ALT=A, REF=G
Action: Flip to A/G, keep beta
```

#### 4. Flip + Swap
```
eQTL: A1=C, A2=T  (complement + reversed)
UKBB: ALT=A, REF=G
Action: Flip to A/G, negate beta
```

#### 5. Palindromic SNP (Resolvable)
```
eQTL: A1=A, A2=T, AF=0.15
UKBB: ALT=A, REF=T, AF=0.18
AF difference < threshold: Assume same orientation
Action: Keep as A/T (if AF concordant)
```

#### 6. Palindromic SNP (Ambiguous)
```
eQTL: A1=A, A2=T, AF=0.50
UKBB: ALT=A, REF=T, AF=0.48
AF ~0.5: Cannot determine strand
Action: EXCLUDE (too ambiguous)
```

### QC Filters

**Allele Frequency Concordance:**
- Compare eQTL AF vs UKBB AF
- Exclude if `|eQTL_AF - UKBB_AF| > 0.20` (default threshold)
- Prevents incorrect strand assignments

**Palindromic SNP Handling:**
- If AF available and clear (not ~0.5): Use AF to determine orientation
- If AF ambiguous (0.45 < AF < 0.55): Exclude
- If no AF available: Exclude (conservative)

**Duplicate Removal:**
- Remove any duplicate SNP positions
- Keep first occurrence (by position sort)

---

## Implementation Details

### File Structure

```
jobs/06_eqtl_harmonization/
├── dxapp.json                    # DNAnexus applet spec
├── src/
│   └── harmonize_eqtl.sh         # Main bash wrapper (enhanced logging)
├── scripts/
│   └── submit_harmonization.R   # Batch job submission
└── docs/
    ├── science.md
    ├── software.md
    └── acceptance-criteria.md
```

### R Script (Inline)

The harmonization logic is **embedded in the bash script** as an inline heredoc:
- Avoids DNAnexus resource path issues
- Ensures R script is always present
- ~540 lines of R code for allele harmonization

**Key Functions:**
- `complement()`: Get DNA base complement
- `is_palindromic()`: Check if SNP is A/T or C/G
- `harmonize_alleles()`: Main harmonization logic (6 scenarios)
- `harmonize_eqtl_main()`: Orchestration function

### Error Handling

**Enhanced logging (2025-10-30):**
- Parameters logged before R execution
- Exit codes captured with `set +e`
- Full R output logged to `harmonization.log`
- Error messages include log contents
- Explicit checks for output files

**Error cases:**
- Missing required columns in eQTL file → FAIL with column list
- No SNPs match by position → FAIL (likely coordinate mismatch)
- All SNPs fail harmonization → FAIL (allele coding issue)
- No SNPs pass AF filter → FAIL (population mismatch)

---

## Deployment

### Deploy Applet

```bash
source .venv/bin/activate
./scripts/job-06/deploy.sh --image-version 2.10 --yes --overwrite
```

### Test Single Job

```bash
./scripts/job-06/run_single_job.sh --gene APOE --cell Ast --chromosome 19
```

### Production Run

```bash
# Test chr19 first
./scripts/job-06/run_all_jobs.sh --chromosome 19 --test

# Full production
./scripts/job-06/run_all_jobs.sh --chromosome all
```

---

## Expected Performance

**Per Job:**
- Runtime: 2-5 minutes
- Cost: <£0.01 (mem1_ssd1_v2_x2 instance)
- SNP match rate: 70-95% (depends on eQTL reference panel)
- Harmonization success rate: >95% of matched SNPs

**Full Pipeline:**
- ~935 gene-cell combinations
- Total runtime: ~2-8 hours (parallel)
- Total cost: ~£5-10
- Expected output: ~935 weight files

---

## Validation Checklist

After running, check:

1. **Match rates** in QC summaries
   - Expect 70-95% match rate
   - <50% suggests coordinate system mismatch

2. **Harmonization actions**
   - Expect mostly "direct" and "swap"
   - High "strand_flip" rate may indicate different reference genome

3. **AF concordance**
   - Mean AF difference should be <0.05
   - >0.10 suggests population mismatch

4. **Output file sizes**
   - Weight files: ~10-500 KB depending on gene region size
   - Very small files (<1 KB) may indicate issues

5. **SNP counts**
   - Expect 50-5000 SNPs per weight file
   - <10 SNPs: too few for meaningful PRS
   - >10000 SNPs: check if region extraction was too broad

---

## Troubleshooting

### Common Issues

**Low match rate (<50%)**
- **Cause:** Coordinate system mismatch (hg19 vs hg38)
- **Fix:** Check eQTL file has chr19/pos19 columns (liftover coordinates)
- **Fix:** Verify Job 05 used hg19 coordinates

**All SNPs fail harmonization**
- **Cause:** Allele coding mismatch (e.g., all complements)
- **Fix:** Check if eQTL uses different strand convention
- **Action:** May need to add global strand flip option

**High AF differences**
- **Cause:** Different reference populations (eQTL vs UKBB)
- **Fix:** This is expected for some eQTL studies
- **Action:** Consider relaxing AF threshold for cross-population eQTL

**No output files created**
- **Cause:** R script error
- **Fix:** Check harmonization.log for R errors
- **Fix:** Verify data.table package installed

---

## Differences from v1

### v1 Bugs (FIXED in v2)

1. **Fabricated alleles** when missing → Now FAILS if alleles unavailable
2. **No strand checking** → Now handles all strand scenarios
3. **SNP ID format mismatches** → Now uses chr:pos matching
4. **No AF validation** → Now checks AF concordance
5. **Silent failures** → Now has comprehensive error logging

### v2 Improvements

- Proper allele harmonization with 6 scenarios
- Palindromic SNP handling with AF disambiguation
- Allele frequency concordance validation
- Comprehensive QC reports
- Enhanced error logging and diagnostics

---

## Next Steps

1. **Deploy Job 06** to DNAnexus
2. **Test with chr19** gene-cell combinations
3. **Validate** QC reports and match rates
4. **Run production** for all chromosomes
5. **Feed outputs** into Jobs 07-10 (PRS methods)

## Related Jobs

- **Upstream:** Job 05 (Format genotypes) provides .bim and .afreq files
- **Upstream:** Job 03 (Catalog eQTL) provides eQTL file IDs
- **Downstream:** Jobs 07-10 (PRS methods) consume weight files

---

## References

- Winkler et al. (2014) "Quality control and conduct of genome-wide association meta-analyses" *Nat Protoc* 9:1192-1212
- Machiela & Chanock (2015) "LDlink: a web-based application for exploring population-specific haplotype structure" *Bioinformatics* 31:3555-3557
- bigsnpr documentation: https://privefl.github.io/bigsnpr/reference/snp_match.html
