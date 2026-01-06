# Job 08 · Rebuild LDpred2 Scoring

Bayesian shrinkage pipeline that consumes harmonised eQTL weights (Job 06) and formatted PLINK genotypes (Job 05) to produce LDpred2 posterior scores and convergence diagnostics for each gene/cell combination.

- **Applet name:** `parkukb_v2_ldpred2`
- **Status:** Draft scaffolding
- **Upstream:** Jobs 04–06 (extraction, formatting, harmonisation)
- **Downstream:** Jobs 09–10 (lassosum, PRS-CS) and cross-method validation

## Quick Start

```bash
source .venv/bin/activate                  # required
./scripts/job-08/deploy.sh                 # build & upload applet
./scripts/job-08/run_single_job.sh         # smoke test (chr19 APOE/Ast)
./scripts/job-08/run_all_jobs.sh --test    # stage test cohort before production
```

Launchers honour `--dry-run` and `--test`. Test mode routes to `/test_outputs/...` folders and restricts manifests to the chr19 validation triad until production sign-off.

## Inputs

- Harmonised weight files from Job 06
- Job 05 PLINK bed/bim/fam shards (possibly multiple chromosomes per combo)
- Optional LD reference (sparse LD matrices, map) and tuning parameters
- Optional covariate / phenotype files (stubs in place for future expansion)

## Outputs

- `*_ldpred2.scores.tsv` – posterior mean PRS per individual
- `*_ldpred2.diagnostics.json` – convergence metrics (posterior h², proportion causal, ESS, iterations, flip/drop counts)
- `*_ldpred2.runtime.log` – execution log (bigsnpr/LDpred2 messages)
- `*_ldpred2.model.rds` – optional posterior object (retained for QA / re-use)

## Why the Rewrite?

The v1 LDpred2 job:

- Loaded only the first `.rds` shard, silently discarding the remaining chromosomes.
- Relied on naive `CHR/BP` matching, ignoring strand flips and ambiguous SNPs.
- Called `snp_fastImputeSimple` incorrectly, leaving missing dosages un-imputed.
- Ignored the `ld_reference` parameter, preventing reproducible LD modelling.

This rebuild:

- Uses manifest-driven inputs and `bigsnpr::snp_match` for allele harmonisation with explicit drop/flip diagnostics.
- Handles multi-chromosome genotypes via per-chromosome slicing and optional sparse LD references.
- Performs proper dosage imputation prior to LDpred2-auto with configurable hyperparameters pulled from Framework config.
- Logs convergence statistics and LD reference provenance with every run.

See `docs/` for scientific rationale, software references, acceptance criteria, and outstanding issues.
