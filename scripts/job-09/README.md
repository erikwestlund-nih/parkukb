# Job 09 · Lassosum Scoring

Launch scripts for the Lassosum (Job 09) DNAnexus applet.

## Quick Start

```bash
source .venv/bin/activate

# Deploy with optional version update and overwrite
./scripts/job-09/deploy.sh --image-version 2.3 --yes --overwrite

# Smoke test with APOE/Ast on chr19 (validated test case)
./scripts/job-09/run_single_job.sh --test --gene APOE --cell Ast --chromosome 19

# Stage full chr19 validation set
./scripts/job-09/run_all_jobs.sh --chromosome 19 --test

# Production sweep (all chromosomes)
./scripts/job-09/run_all_jobs.sh --chromosome all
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
- Lassosum outputs: `/outputs/lassosum_scores/chr{CHR}/`

Use `--test` to route to `/test_outputs/...` paths. Submission logs are saved under `scripts/logs/lassosum_submission_*.csv`.

## Validated Test Case

The APOE/Ast/chr19 combination is the recommended smoke test for Lassosum:
- Gene: APOE (chr19)
- Cell type: Ast (astrocytes)
- Confirmed present in manifest with Lassosum-compatible inputs
