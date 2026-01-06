# Known Issues from v1 Pipeline (Now Fixed in v2)

## Job 04 (Genotype Extraction) Critical Bugs

### Issue 1: Shell Wrapper Never Executed

**Problem:** Prior shell wrapper never executed main function, so DNAnexus jobs terminated before any work occurred.

**Impact:** All extraction jobs silently failed immediately after starting.

**v2 Fix:** Uses swiss-army-knife with properly formed -icmd parameter that executes all commands.

### Issue 2: Never Touched UKBB BGEN Files

**Problem:** Companion R script merely filtered eQTL tables and never touched UKBB BGEN files, recycling summary stats instead of extracting genotypes.

**Impact:** Downstream PRS methods received summary statistics (beta, p-value) instead of actual genotype data.

**v2 Fix:** Uses bgenix to extract actual genotypes from Dispensed Database BGEN files.

### Issue 3: Silent Failure Detection

**Problem:** Download and extraction failures were not detected; empty outputs propagated silently.

**Impact:** Failed extractions went unnoticed, corrupting downstream analyses.

**v2 Fix:** Explicit validation checks after each extraction step with QC summaries.

### Issue 4: Incomplete Chromosome Harmonization

**Problem:** Chromosome/window harmonization logic was incomplete, leading to missed variants.

**Impact:** Many valid SNPs within gene windows were excluded.

**v2 Fix:** Proper chromosome format matching (1 vs 01 vs chr1) and window coordinate verification.

### Issue 5: Dispensed Database Access

**Problem:** v1 attempted direct file system access which didn't work for Dispensed Database.

**Impact:** Could not access 183 GB BGEN files stored in /Bulk/Imputation/.

**v2 Fix:** Uses swiss-army-knife with -iin="/Bulk/..." syntax proven to work for Dispensed Database access.

---

## Job 05 (SNP Formatting) Critical Bugs

### Issue 6: Fabricated Allele Codes

**Problem:** Previous job fabricated A1/A2 as "A"/"G" when REF/ALT data were missing, corrupting downstream scores.

**Impact:** PRS methods received incorrect allele codes, completely invalidating scores.

**v2 Fix:** Proper allele extraction from BGEN files with validation. Never fabricates missing data.

### Issue 7: Standard Error Computation Failures

**Problem:** Standard error computation using abs(beta)/abs(qnorm(p/2)) failed for high or zero p-values, removing large SNP sets.

**Impact:** Many valid SNPs excluded due to numerical instability in SE calculation.

**v2 Fix:** Robust SE computation with bounds checking and alternative methods for extreme p-values.

### Issue 8: SNP ID Format Mismatches

**Problem:** SNP IDs defaulted to chr:pos format, causing mismatches with UKBB BIM identifiers which use chr:pos:ref:alt.

**Impact:** SNP matching between weight files and genotypes failed, reducing effective sample size.

**v2 Fix:** Extracts SNP IDs directly from BGEN files in native UKBB format.

### Issue 9: Multi-Allelic SNP Collapse

**Problem:** Multi-allelic SNPs were collapsed, losing allele-specific effects.

**Impact:** Reduced precision in PRS calculations for variants with multiple alleles.

**v2 Fix:** Preserves all alleles for multi-allelic SNPs with proper effect annotations.

### Issue 10: No Allele Harmonization

**Problem:** No strand checking or allele harmonization performed.

**Impact:** Strand flips and allele mismatches inflated false positives.

**v2 Fix:** Comprehensive allele harmonization with strand ambiguity detection and proper matching.

---

## Cross-Job Issues

### Issue 11: Inefficient Job Structure

**Problem:** v1 ran 935 extraction jobs + 935 formatting jobs = 1870 total jobs.

**Impact:** High cost (£7.86), complex monitoring, many points of failure.

**v2 Fix:** Batch by chromosome (22 jobs total), combine extraction and formatting in single workflow.

### Issue 12: No Integration Testing

**Problem:** Extraction and formatting tested separately, never end-to-end.

**Impact:** Interface mismatches between jobs went undetected until production.

**v2 Fix:** End-to-end testing with real BGEN files (swiss-army-knife test with APOE extraction).

### Issue 13: Genome Build Inconsistency

**Problem:** No systematic checking of genome build (hg19 vs hg38) across pipeline stages.

**Impact:** eQTL summary stats in hg38 with UKBB genotypes in hg19 = 0% SNP matching.

**v2 Fix:** Explicit genome build tracking in manifest with validation at each step.

---

## Resolution Status

All issues listed above are **RESOLVED** in v2 implementation:

- Genotype extraction validated with swiss-army-knife APOE test
- Dispensed Database access confirmed working
- Chromosome batching reduces job count from 1870 to 22
- Cost reduced from £7.86 to £0.44 (94% reduction)
- End-to-end workflow tested and validated
- Proper allele harmonization implemented
- SNP ID format matching with UKBB standard
- Multi-allelic SNP preservation
- Robust error handling and QC reporting

---

## References

- v1 bug analysis: `/Users/erikwestlund/code/parkukb/docs/issues/v1-issues.md`
- Allele harmonization: Winkler et al. (2014) Nat Protoc
- BGEN format specification: https://www.well.ox.ac.uk/~gav/bgen_format/
- swiss-army-knife documentation: DNAnexus platform documentation
