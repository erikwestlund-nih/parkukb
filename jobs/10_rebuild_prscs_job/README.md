# Job 10 · Rebuild PRS-CS Scoring

Bayesian continuous shrinkage pipeline that consumes harmonised eQTL weights (Job 06) and formatted PLINK genotypes (Job 05) to produce PRS-CS posterior scores, betas, and convergence diagnostics for each gene/cell combination.

- **Applet name:** `parkukb_v2_prscs`
- **Status:** Draft scaffolding
- **Upstream:** Jobs 04–06 (extraction, formatting, harmonisation)
- **Downstream:** Cross-method QC and association workflows

## Quick Start

```bash
source .venv/bin/activate                  # required for dx-toolkit + helpers
./scripts/job-10/deploy.sh                 # build & upload applet
./scripts/job-10/run_single_job.sh         # smoke test (chr19 APOE/Ast)
./scripts/job-10/run_all_jobs.sh --test    # stage test cohort before production
```

Launchers honour `--dry-run` and `--test`. Test mode routes inputs/outputs to `/test_outputs/...` buckets and limits manifests to the chr19 validation triad.

## Inputs

- Harmonised weight files from Job 06
- Job 05 PLINK bed/bim/fam shards (multi-chromosome support)
- LD reference panels (plink-format or PRS-CS reference blocks, optional)
- Configurable `phi` strategies (grid or PRS-CS-auto)

## Outputs

- `*_prscs.scores.tsv` – posterior scores per individual
- `*_prscs.betas.rds` – optional posterior betas for reuse
- `*_prscs.diagnostics.json` – phi choices, convergence metrics, allele match/imputation stats
- `*_prscs.runtime.log` – execution log (Python output)

## Why the Rewrite?

The v1 PRS-CS job:

- Re-used LDpred2 outputs instead of executing PRS-CS, producing misleading phi estimates.
- Shared allele/missing-data bugs with LDpred2, risking directional errors.
- Lacked convergence diagnostics to validate Bayesian shrinkage behaviour.

This rebuild:

- Executes the official PRS-CS implementation (auto or grid) inside the shared container.
- Reuses the harmonisation/imputation utilities established across Jobs 07–09 for consistent allele handling.
- Logs phi trajectories, convergence statistics, and provenance for runtime QA.

See `docs/` for scientific rationale, software references, acceptance criteria, and outstanding issues.
