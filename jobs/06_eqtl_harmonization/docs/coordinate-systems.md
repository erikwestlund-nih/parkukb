# Coordinate System Handling in eQTL Harmonization

## Critical Issue: Genome Build Mismatch

**Problem:**

- eQTL summary statistics: hg38/GRCh38 coordinates
- UK Biobank genotypes: hg19/GRCh37 coordinates
- Direct position matching will fail for SNPs where coordinates differ between builds

## Impact

**v1 Pipeline Failure:**

The v1 analysis suffered from 0% SNP matching rates because it attempted to match hg38 eQTL positions directly against hg19 genotypes without coordinate conversion. This was the most critical bug in the original pipeline.

**Expected coordinate shifts:**

- Most SNPs: Small shifts (few base pairs)
- Some regions: Larger shifts due to assembly changes
- A few SNPs: May change chromosomes or be unmappable

## Solution Approaches

### Option 1: Convert eQTL Coordinates (Recommended)

**Approach:**

Convert eQTL hg38 coordinates to hg19 before harmonization using liftOver.

**Advantages:**

- One-time conversion during eQTL processing (Job 03)
- All downstream steps use consistent hg19 coordinates
- Matches UKBB data directly

**Implementation:**

```r
# Add liftOver step to process_eqtl_data() function
library(rtracklayer)
chain <- import.chain("hg38ToHg19.over.chain")
eqtl_gr <- GRanges(seqnames = eqtl$chr38,
                   ranges = IRanges(start = eqtl$pos38, width = 1))
eqtl_hg19 <- liftOver(eqtl_gr, chain)
```

**Requirements:**

- hg38ToHg19 chain file from UCSC
- Bioconductor rtracklayer package
- Handle unmappable variants (remove or flag)

### Option 2: Convert UKBB Coordinates

**Approach:**

Convert UKBB hg19 coordinates to hg38 during genotype extraction.

**Disadvantages:**

- UKBB genotypes are standardized in hg19
- Would require converting all extracted genotypes
- Inconsistent with UKBB documentation
- Not recommended

### Option 3: Match by rsID

**Approach:**

Match variants by rsID instead of genomic position.

**Challenges:**

- eQTL data uses "snps" column (format varies: rs numbers, chr:pos, etc.)
- UKBB .bim files may or may not have rsIDs
- rsID changes between dbSNP versions
- Multi-allelic sites have same rsID
- Not reliable for all SNPs

**Verdict:** Use as fallback only, not primary method

## Recommended Implementation

**Job 03 (Current Session):**

1. Process raw eQTL files as-is (keep original hg38 coordinates)
2. Document coordinate system in manifest
3. Store both chr38/pos38 AND prepare for liftOver

**Job 06 (Harmonization):**

1. Load eQTL data with hg38 coordinates
2. Apply liftOver to convert to hg19
3. Match against UKBB hg19 genotypes
4. Flag unmappable variants
5. Continue with allele harmonization

**Required additions:**

- Add liftOver chain file to project resources
- Add rtracklayer to container dependencies
- Create coordinate conversion function
- Add QC check for conversion success rate

## Data Files

**Chain file location:**

```
http://hgdownload.soe.ucsc.edu/goldenPath/hg38/liftOver/hg38ToHg19.over.chain.gz
```

**Expected in project:**

```
data/source/public/liftover_chains/hg38ToHg19.over.chain.gz
```

## Quality Control

**Expected conversion rates:**

- 98-99% of SNPs should convert successfully
- Unconverted SNPs typically in:
  - Centromeric regions
  - Unmapped/unplaced contigs
  - Regions with major assembly changes

**Per-gene QC checks:**

```r
# After liftOver
original_snps <- nrow(eqtl_hg38)
converted_snps <- length(eqtl_hg19_lifted)
conversion_rate <- converted_snps / original_snps

if (conversion_rate < 0.95) {
  warning(sprintf("Low conversion rate: %.1f%%", conversion_rate * 100))
}
```

## Testing Strategy

**Test case:**

APOE gene on chr19 (minimal coordinate changes between builds)

**Validate:**

1. Extract hg38 positions for APOE eQTLs
2. Apply liftOver
3. Compare to known hg19 positions
4. Verify match rates

**Example positions:**

```
APOE rs429358:
  hg38: chr19:44908684
  hg19: chr19:45411941
  Difference: ~500kb shift
```

## References

**UCSC Genome Browser:**

- LiftOver tool: https://genome.ucsc.edu/cgi-bin/hgLiftOver
- Chain files: http://hgdownload.soe.ucsc.edu/downloads.html

**Bioconductor:**

- rtracklayer: https://bioconductor.org/packages/rtracklayer/
- GenomicRanges: https://bioconductor.org/packages/GenomicRanges/

**UK Biobank:**

- Genotype coordinates confirmed as hg19/GRCh37 in UKBB documentation

**PsychENCODE eQTL data:**

- Uses hg38/GRCh38 reference genome (chr38, pos38 columns in raw files)

## Status

- [ ] Add liftOver chain file to project
- [ ] Add rtracklayer to Docker container (Job 01)
- [ ] Implement coordinate conversion in harmonization script
- [ ] Add QC checks for conversion rates
- [ ] Test with chr19 data
- [ ] Document conversion results in harmonization QC reports

## See Also

- `/functions/process_eqtl_data.R` - eQTL processing with hg38 coordinates documented
- `jobs/04_extract_bgen_regions/` - UKBB genotype extraction (hg19)
- `docs/issues/v1-issues.md` - v1 coordinate mismatch bug description
