# Scientific Rationale

## Genotype Extraction

### Why Extract Genotypes (Not Summary Statistics)

**Requirement:** PRS methods require genotype data (individual-level allele counts) to:

1. Calculate LD structure from reference panel
2. Weight SNPs based on correlation structure
3. Generate individualized risk scores
4. Cross-validate against independent datasets

**Critical:** eQTL summary statistics (beta, SE, p-value) cannot substitute for genotypes. v1 pipeline error of using summary stats invalidated all PRS calculations.

### Genomic Windows

**Gene ± 100 kb windows** capture:

1. Regulatory elements (enhancers, silencers)
2. LD structure around functional variants
3. Cis-eQTLs (typically within 1 Mb of gene)
4. Balanced signal-to-noise (larger windows add noise)

**Reference:** GTEx Consortium (2017). Genetic effects on gene expression across human tissues. Nature 550, 204–213.

### UK Biobank Genotypes

**Why UK Biobank:**

1. Large sample size (502,411 individuals)
2. Imputed genotypes (HRC reference, 96M variants)
3. Well-characterized phenotypes
4. Standardized QC pipeline
5. Available via Dispensed Database on RAP

**Genome Build:** hg19/GRCh37 (critical to match with eQTL data)

**Format:** BGEN v1.2 with 8-bit probability encoding

**Reference:** Bycroft et al. (2018). The UK Biobank resource with deep phenotyping and genomic data. Nature 562, 203–209.

---

## SNP Formatting and Harmonization

### Why Allele Harmonization is Critical

**Problem:** eQTL effect sizes and genotype alleles must be aligned:

- eQTL beta represents effect of reference allele
- Genotypes encoded as allele dosage (0, 1, 2)
- Strand differences cause sign flips
- Palindromic SNPs ambiguous without context

**Impact of Misalignment:**

- Sign flips reverse effect direction (protective → risk)
- Inflated false positives
- Reduced predictive accuracy
- Invalid PRS scores

**Reference:** Winkler, T. W. et al. (2014). Quality control and conduct of genome-wide association meta-analyses. Nat Protoc 9, 1192–1212.

### Strand Ambiguity

**Palindromic SNPs:** A/T and C/G cannot be distinguished on opposite strands

**Resolution Strategy:**

1. Check allele frequencies in eQTL vs UKBB
2. If frequencies match (within 0.1): assume same strand
3. If frequencies complement (sum to 1): flip strand
4. If ambiguous: exclude SNP with warning

**Conservative Approach:** Exclude ambiguous SNPs when uncertain to avoid errors.

### Multi-Allelic SNPs

**Preservation Required:**

- Many functional variants are multi-allelic
- Collapsing to bi-allelic loses information
- Effect sizes are allele-specific

**Implementation:**

- Extract all alleles from BGEN
- Annotate effects for each allele separately
- PRS methods handle multi-allelic variants natively

### Standard Error Computation

**Robust Method:**

```
SE = |beta| / |qnorm(p/2)|
```

**With Safeguards:**

1. Check p-value bounds (0 < p < 1)
2. Use alternative if p → 0 or p → 1
3. Cap SE at reasonable maximum
4. Validate beta/SE ratio

**Critical:** v1 failed for extreme p-values, v2 uses bounded computation.

---

## Batch Processing Strategy

### Why Chromosome Batching

**Efficiency:**

- BGEN files organized by chromosome (46 total)
- Each BGEN is 183 GB
- Downloading once per chromosome vs 935 times
- Internal RAP transfers are FREE

**Cost Reduction:**

- v1: 935 extractions + 935 formatting = 1870 jobs = £7.86
- v2: 22 chromosomes with combined workflow = £0.44
- 94% cost reduction

**Implementation:**

1. Group genes by chromosome
2. Download BGEN + index once
3. Extract all gene windows on that chromosome
4. Format immediately after extraction
5. Upload formatted weight files

---

## Quality Control

### Extraction QC

**Validation Checks:**

1. SNP count within expected range (500-2000 per 200kb)
2. All SNPs within genomic window
3. Chromosome consistency
4. Sample count matches UKBB (502,411)

**Warning Thresholds:**

- < 100 SNPs: Very sparse (check coordinates)
- 0 SNPs: Likely error (investigate)
- > 5000 SNPs: Unusually dense (verify window)

### Formatting QC

**Harmonization Metrics:**

1. Allele match rate (target > 95%)
2. Strand flip rate (expect 5-15%)
3. Multi-allelic SNP count
4. Unresolved SNP count (should be minimal)

**Validation:**

- Compare SNP lists between extraction and formatted output
- Verify allele codes match UKBB reference
- Check effect direction consistency

---

## References

**Genomic Methods:**

- GTEx Consortium (2017). Genetic effects on gene expression across human tissues. Nature 550, 204–213.
- Winkler, T. W. et al. (2014). Quality control and conduct of genome-wide association meta-analyses. Nat Protoc 9, 1192–1212.

**UK Biobank:**

- Bycroft et al. (2018). The UK Biobank resource with deep phenotyping and genomic data. Nature 562, 203–209.
- UK Biobank genotypes: https://biobank.ndph.ox.ac.uk/showcase/label.cgi?id=100319

**BGEN Format:**

- Band, G. & Marchini, J. (2018). BGEN: a binary file format for imputed genotype and haplotype data. https://www.well.ox.ac.uk/~gav/bgen_format/

**PRS Methods:**

- Choi, S. W. & O'Reilly, P. F. (2019). PRSice-2: Polygenic Risk Score software for biobank-scale data. GigaScience 8, giz082.
- Privé, F. et al. (2020). LDpred2: better, faster, stronger. Bioinformatics 36, 5424–5431.
