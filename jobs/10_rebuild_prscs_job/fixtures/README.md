# PRS-CS Job Fixtures

Minimal synthetic test data for debugging PRS-CS job locally.

## Files

- `test_weights.txt` - Harmonized weight file (10 SNPs from APOE region on chr19)
- `test.fam` - Sample file (5 individuals)
- `test_chr19.bed/bim/fam` - PLINK genotype files (10 SNPs, 5 individuals)

## Usage

Run PRS-CS script in Docker container:

```bash
cd /Users/erikwestlund/code/parkukb_v2/jobs/10_rebuild_prscs_job
docker run --rm -v $(pwd)/fixtures:/work -v $(pwd)/src:/src -w /work \
  ghcr.io/jhbiostatcenter/parkukb-analysis:2.3 \
  bash /src/run_prscs.sh
```

## Data Characteristics

- Chromosome: 19 (APOE region)
- SNPs: 10 variants around APOE locus
- Samples: 5 synthetic individuals
- All genotypes: Random but valid (0/1/2)
- Alleles: A/C/G/T (no palindromic for simplicity)
