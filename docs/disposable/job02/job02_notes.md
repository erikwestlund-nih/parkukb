# Job 02 · Phenotype Extraction (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- **Required parameter**: `dataset_id` (UK Biobank dataset or cohort handle, e.g., `project-xxx:dataset-yyy`).
- **Optional parameters**:
  - `output_prefix` (defaults to `pd_phenotypes`).
  - `field_list_file` (custom CSV/TXT list of field IDs; otherwise uses baked-in manifest).
- **Local resources**:
  - `jobs/02_extract_phenotype_data/resources/ukbb_field_list.txt`.
  - `jobs/02_extract_phenotype_data/resources/process_phenotypes.R`.
- **Configuration & scripts**:
  - DNAnexus specification: `jobs/02_extract_phenotype_data/dxapp.json`.
  - Launcher helpers: `scripts/job-02/{deploy,run_single_job,run_all_jobs}.sh`.

## 2. Methods / Approach

- **Primary workflow**:
  - Invoke DNAnexus `table-exporter` app via bash wrapper to materialise UKBB fields.
  - Execute `process_phenotypes.R` inside DNAnexus job to compute derived outcomes, incident/prevalent splits, covariates, and PLINK-ready phenotypes.
- **Tooling**:
  - Runs on DNAnexus Ubuntu 20.04 base image (`mem1_ssd1_v2_x16`).
  - Utilises R packages (`data.table`, `dplyr`, `tidyr`, `readr`, `lubridate`, `stringr`, `optparse`, `jsonlite`) installed via `execDepends`.
  - `jq` used for JSON post-processing.
- **Key transformations**:
  - Harmonises PD definitions (incident vs prevalent vs all-cause).
  - Constructs covariate tables (demographics, lifestyle, biomarkers).
  - Generates PLINK phenotype files (FID/IID + outcome columns).

## 3. Outputs

- `*_phenotypes.csv` — comprehensive dataset with outcomes, covariates.
- `*_plink.txt` — PLINK format phenotypes (primary outcome).
- `*_plink_incident.txt` — incident-only PLINK phenotypes.
- `*_covariates.txt` — tab-separated covariates.
- `*_summary.txt` / `.json` — counts, QC metrics.
- `*_data_profile.txt` — column inventory & distribution stats.
- `*_field_manifest.csv` — list of extracted UKBB field IDs and descriptions.

## 4. Dependency Notes

- **Runtime dependencies**: DNAnexus table-exporter app, R runtime, `dx-toolkit`.
- **Credentials**: DNAnexus access to target dataset; no GHCR/dependency on Job 01 container.
- **Downstream consumers**: Jobs 07–10 (PRS scoring) expect PLINK phenotypes; future validation notebooks reference summary outputs only.

## 5. Execution Walkthrough (Current State)

1. `source .venv/bin/activate` (for dx helper scripts).
2. `./scripts/job-02/deploy.sh` — build/upload updated applet if needed.
3. `./scripts/job-02/run_single_job.sh --dataset-id ...` — smoke test on small cohort.
4. `./scripts/job-02/run_all_jobs.sh --dataset-id ...` — orchestrated extraction (supports `--dry-run`).
5. Download summary artefacts via `dx download <job-id>:*.summary.*` for documentation.

## 6. Validation Highlights

- README documents expected participant counts (~500k) and PD case prevalence; use to benchmark summary outputs.
- `summary_statistics` file enumerates case/control breakdown and missingness.
- `data_profile` file captures column-level QC (type, missing values, distributions).
- Field manifest ensures reproducibility of extraction set; cross-check with `ukbb_field_list.txt`.

## 7. Outstanding Questions / Follow-Ups

- Confirm default dataset handle for documentation examples (avoid referencing PHI).
- Verify whether `data_profile` is emitted in latest runs (dxapp.json lists it; ensure script writes file).
- Align naming conventions for PLINK outputs with downstream scripts (Jobs 07–10) before notebook publication.
