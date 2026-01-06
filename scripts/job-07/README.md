# Job 07 · PRSice2 Scoring

Submit DNAnexus jobs that run PRSice2 (Job 07) against harmonised weight files and formatted PLINK shards.

```bash
source .venv/bin/activate                  # required
./scripts/job-07/deploy.sh                 # rebuild /jobs/parkukb_v2_prsice2
./scripts/job-07/run_single_job.sh         # smoke test (APOE_Ast chr19)
./scripts/job-07/run_all_jobs.sh --test    # stage test triad (chr19 genes)
```

`--dry-run` prints intended commands without submitting; `--test` switches inputs/outputs to `/test_outputs/...` and restricts to the chr19 validation cohort.

## Scripts

- `deploy.sh` – packages the Job 07 applet (`jobs/07_rebuild_prsice2_job/`) and pushes to DNAnexus.
- `run_single_job.sh` – submit one gene/cell combination (defaults to APOE/Ast on chr19).
- `run_all_jobs.sh` – bulk submission driver (one dx run per manifest row; supports sequential or bulk mode).

Logs land in `scripts/logs/prsice2_submission_*.csv` so we can track job IDs and statuses.

## Expected Data Locations

- Job 05 PLINK shards: `/outputs/formatted_genotypes/chr{CHR}/{gene}_{cell}.{bed,bim,fam}`
- Job 06 weights/QC: `/outputs/harmonized_weights/chr{CHR}/{gene}_{cell}_weights.txt`
- Job 07 outputs (this job): `/outputs/prsice2_scores/chr{CHR}/`

Override these with `--genotypes`, `--weights`, and `--destination` flags as needed. Use `--manifest` to point at a local manifest (default `data/final/public/gene_cell_manifest_v1.0.csv`).
