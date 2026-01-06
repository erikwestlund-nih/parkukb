# Job 07 · Rebuild PRSice2 Scoring

Clumping-and-thresholding pipeline that consumes harmonised eQTL weights (Job 06) and formatted PLINK genotypes (Job 05) to generate per-threshold PRSice2 scores for each gene/cell combination.

- **Applet name:** `parkukb_v2_prsice2`
- **Status:** In development
- **Upstream:** Jobs 04–06 (extraction, formatting, harmonisation)
- **Downstream:** Jobs 08–10 (LDpred2, lassosum, PRS-CS) plus cross-method validation

## Quick Start

```bash
source .venv/bin/activate                 # required for dx-toolkit + helpers
./scripts/job-07/deploy.sh                # rebuild DNAnexus applet
./scripts/job-07/run_single_job.sh        # smoke test on chr19 APOE/Ast combo
./scripts/job-07/run_all_jobs.sh --test   # stage test shard (chr19 triad)
```

All launchers respect `--dry-run` and `--test`. The `--test` flag redirects inputs/outputs to `/test_outputs/...` buckets and restricts manifests to the chr19 validation set until production is approved.

## Inputs

- Harmonised weight file from Job 06 (`*_weights.txt`)
- PLINK bed/bim/fam files from Job 05 (QC’d genotypes)
- Optional covariate / phenotype files (planned; stub parameters provided)
- Clumping + threshold configuration drawn from Framework config or CLI options

## Outputs

- `*_prsice.all_score` – scores for every p-value threshold
- `*_prsice.summary.tsv` – structured table of per-threshold SNP counts, betas, and variance explained
- `*_prsice.log` – PRSice2 execution log (retained for debugging)
- `*_matching_qc.json` – allele/concordance diagnostics between weights and target genotypes

## Why a Rebuild?

The v1 PRSice2 implementation suffered from brittle file ID references, chromosome filtering bugs (`sort -nu` dropped chrX/Y), missing allele sanity checks, and eager download of unused shards. This rewrite:

- Resolves assets and destinations through manifests/configuration
- Performs pre-flight allele validation against the PLINK target prior to scoring
- Preserves sex chromosomes by treating chromosome labels as strings throughout
- Downloads only the shard required for the focal gene/cell pair
- Surfaces run diagnostics so QA can monitor match rates and ambiguous SNP handling

See `docs/` for scientific rationale, software references, acceptance criteria, and outstanding issues.
