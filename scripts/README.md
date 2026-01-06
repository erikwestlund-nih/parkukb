# Submission Scripts

Clean, easy-to-use scripts for running DNAnexus jobs.

## Prerequisites

**Always activate the venv first:**
```bash
source .venv/bin/activate
```

## Available Jobs

### Job 02: Phenotype Extraction

- `job-02/deploy.sh` – build/deploy applet (free)
- `job-02/run_single_job.sh` – test run (≈£0.20, 15 min)
- `job-02/run_all_jobs.sh` – production run (≈£0.20, 15 min, confirmation required)

See `job-02/README.md` for options (`--dataset`, `--dry-run`, etc.).

### Job 04: BGEN Extraction

- `job-04/run_single_job.sh` – one gene/cell combo (default APOE_Ast)
- `job-04/run_all_jobs.sh` – chunked batches (default 32 combos/job; supports `--mode bulk|sequential`)

See `job-04/README.md` for chunk sizing and confirmation workflow.

### Job 05: Format Genotypes for PRS

- `job-05/deploy.sh` – build/deploy applet (free)
- `job-05/run_single_job.sh` – single formatting job
- `job-05/run_all_jobs.sh` – bulk or per-chromosome formatting

See `job-05/README.md` for manifests, QC notes, and batching options.

### Job 06: eQTL Harmonisation

- `job-06/deploy.sh` – build/deploy applet (free)
- `job-06/run_single_job.sh` – single harmonisation job
- `job-06/run_all_jobs.sh` – bulk or per-chromosome harmonisation

See `job-06/README.md` for AF thresholds and monitoring guidance.

## Structure

```
scripts/
  job-02/
    README.md
    deploy.sh
    run_single_job.sh
    run_all_jobs.sh
  job-04/
    README.md
    run_single_job.sh
    run_all_jobs.sh
  job-05/
    README.md
    deploy.sh
    run_single_job.sh
    run_all_jobs.sh
  job-06/
    README.md
    deploy.sh
    run_single_job.sh
    run_all_jobs.sh
  logs/                # All submission logs go here
```

## Logs

All submission logs are saved to `scripts/logs/` with timestamps.

## Adding New Jobs

When creating scripts for a new job:

1. Create directory: `scripts/job-NN/`
2. Add README.md explaining the job
3. Create submission scripts with clear names
4. Make scripts check for venv activation
5. Save logs to `scripts/logs/`

## Tips

**Check if venv is active:**
```bash
echo $VIRTUAL_ENV
```

**Monitor recent jobs:**
```bash
dx find jobs --created-after=-1h
```
