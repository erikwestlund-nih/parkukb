# Job 09 · Rebuild Lassosum Scoring

Elastic-net shrinkage pipeline that consumes harmonised eQTL weights (Job 06) and formatted PLINK genotypes (Job 05) to produce lassosum2 scores and per-grid diagnostics for each gene/cell combination.

- **Applet name:** `parkukb_v2_lassosum`
- **Status:** Draft scaffolding
- **Upstream:** Jobs 04–06 (extraction, formatting, harmonisation)
- **Downstream:** Jobs 10+ (PRS-CS) and cross-method QC

## Quick Start

```bash
source .venv/bin/activate                  # required for dx-toolkit + helpers
./scripts/job-09/deploy.sh                 # build & upload applet
./scripts/job-09/run_single_job.sh         # smoke test (chr19 APOE/Ast)
./scripts/job-09/run_all_jobs.sh --test    # stage test cohort before production
```

Launchers honour `--dry-run` and `--test`. Test mode routes inputs/outputs to `/test_outputs/...` buckets and filters manifests to the chr19 validation triad.

## Inputs

- Harmonised weight files from Job 06 (with `BETA`, `SE`, `P`, etc.)
- Job 05 PLINK bed/bim/fam shards (multi-chromosome support)
- Optional LD reference artefacts (sparse correlations and maps)
- Configurable λ/`s` grids and effective sample sizes

## Outputs

- `*_lassosum.scores.tsv` – posterior scores for each λ/s combination (one column per grid)
- `*_lassosum.betas.rds` – optional coefficient matrix for downstream reuse
- `*_lassosum.diagnostics.json` – matched SNP counts, flips, imputation stats, selected λ/s, effective sample size
- `*_lassosum.runtime.log` – execution log (R output)

## Why the Rewrite?

The v1 lassosum job:

- Processed only the first PLINK shard per gene/cell combination.
- Hard-coded the effective sample size (`n_eff`) to 424 for every run.
- Mis-translated the published `s` values into lassosum2’s `delta`, yielding incorrect penalisation.
- Downloaded phenotype files but never used them for tuning/validation.

This rebuild:

- Uses manifest-driven inputs and `bigsnpr::snp_match` for allele harmonisation with explicit diagnostics.
- Aggregates multi-chromosome genotypes, imputes missing dosages, and runs lassosum2 across configurable λ/`s` grids.
- Records effective sample sizes, grid metadata, and convergence notes for QA and downstream selection.

See `docs/` for scientific rationale, software references, acceptance criteria, and outstanding issues.
