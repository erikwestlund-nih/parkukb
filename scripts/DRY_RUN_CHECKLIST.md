# Dry-Run Checklist: Jobs 02, 03, and 04

Follow this mini runbook to validate the new launcher scripts without incurring compute charges. All commands assume the repo root at `/Users/erikwestlund/code/parkukb_v2`.

---

## 0. Session Setup

```bash
cd /Users/erikwestlund/code/parkukb_v2
source .venv/bin/activate
```

The launcher scripts export `PROJECT_ROOT` themselves, but activating the venv first keeps `dx` and Python helpers on PATH.

---

## 1. Job 02 – Phenotype Extraction (dry run)

```bash
./scripts/job-02/run_single_job.sh --dry-run
./scripts/job-02/run_single_job.sh --test --dry-run
./scripts/job-02/run_all_jobs.sh --dry-run
./scripts/job-02/run_all_jobs.sh --test --dry-run
```

Both commands should echo the resolved dataset ID, destinations, and job name from `.env` without submitting a DNAnexus job.

---

## 2. Job 03 – Manifest Curation (local confirmation)

Job 03 stays local; just confirm the instructions still work.

```bash
quarto render notebooks/03_curate_target_manifests/job-03-complete-summary.qmd
# or knit inside R/RStudio if preferred
```

Ensure the notebook reads/writes the same manifest paths referenced in `.env`.

---

## 3. Job 04 – BGEN Extraction (dry run)

```bash
./scripts/job-04/run_single_job.sh --dry-run
./scripts/job-04/run_all_jobs.sh --chromosome 19 --test --dry-run
./scripts/job-04/run_all_jobs.sh --chromosome all --dry-run
```

Expect to see the underlying `Rscript … submit_bgen_extraction.R` commands, manifest, and destination, with no DNAnexus submissions.

---

## 4. Job 05 – Formatting (dry run)

```bash
./scripts/job-05/run_single_job.sh --test --dry-run
./scripts/job-05/run_all_jobs.sh --chromosome 19 --test --dry-run
./scripts/job-05/run_all_jobs.sh --mode sequential --dry-run
```

The `--test` flag routes to the `/test_outputs/**` buckets unless you override the paths explicitly.

---

## 5. Job 06 – Harmonisation (dry run)

```bash
./scripts/job-06/run_single_job.sh --test --dry-run
./scripts/job-06/run_all_jobs.sh --chromosome 19 --test --dry-run
./scripts/job-06/run_all_jobs.sh --chromosome all --dry-run
```

---

## 6. Optional: Submit & Cancel Test Jobs

When ready to confirm end-to-end wiring, rerun without `--dry-run` and immediately terminate the queueing jobs so they stop in `/test_outputs/` (use `--test`) or the production folder.

Example (Job 02 single test):

```bash
./scripts/job-02/run_single_job.sh --test
dx find jobs --name 'test_phenotype_extraction' --created-after=-5m --brief
dx terminate job-XXXXXXXX
```

Example (Job 04 chr19 test):

```bash
./scripts/job-04/run_all_jobs.sh --chromosome 19 --test
dx find jobs --name 'extract_*' --created-after=-5m --brief
dx terminate <each_job_id>
```

Terminate promptly to avoid runtime charges.

---

## 7. Ready for Production Runs

Once the dry runs look good, production launches become one-liners thanks to `.env` defaults. Remove `--dry-run`/`--test` and add `--yes` to skip prompts when you are ready for the real workloads.
