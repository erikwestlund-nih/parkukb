# Job 08 · LDpred2 Scoring

Launch scripts for the LDpred2 (Job 08) DNAnexus applet.

## Quick Start

```bash
source .venv/bin/activate

# Deploy with optional version update and overwrite
./scripts/job-08/deploy.sh --image-version 2.3 --yes --overwrite

# Smoke test with APOE/Ast on chr19 (validated test case)
./scripts/job-08/run_single_job.sh --test --gene APOE --cell Ast --chromosome 19

# Stage full chr19 validation set
./scripts/job-08/run_all_jobs.sh --chromosome 19 --test

# Production sweep (all chromosomes)
./scripts/job-08/run_all_jobs.sh --chromosome all
```

## Deploy Options

- `--image-version <version>` - Update dxapp.json version before building
- `--overwrite, -f` - Overwrite existing applet
- `--yes` - Skip confirmation prompts
- `--dry-run` - Show commands without executing

## Key Folders

Defaults (override via flags):

- Genotypes: `/outputs/formatted_genotypes/chr{CHR}/{gene}_{cell}.{bed,bim,fam}`
- Harmonised weights: `/outputs/harmonized_weights/chr{CHR}/{gene}_{cell}_weights.txt`
- LDpred2 outputs: `/outputs/ldpred2_scores/chr{CHR}/`

Use `--test` to route to `/test_outputs/...` paths. Submission logs are saved under `scripts/logs/ldpred2_submission_*.csv`.

## Validated Test Case

The APOE/Ast/chr19 combination is the recommended smoke test for LDpred2:
- Gene: APOE (chr19)
- Cell type: Ast (astrocytes)
- Confirmed present in manifest with LDpred2-compatible inputs
