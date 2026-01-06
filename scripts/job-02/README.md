# Job 02 · Phenotype Extraction

Submit the Parkinson's phenotype extraction applet to DNAnexus.

```bash
source .venv/bin/activate               # required
./scripts/job-02/run_single_job.sh      # single run (defaults to /outputs/phenotypes/)
./scripts/job-02/run_all_jobs.sh        # production (writes to /outputs/phenotypes/)
```

Both scripts honour `--dry-run` (preview commands) and `--yes` (skip prompts). Use `--test` to target `/test_outputs/` automatically.

---

## `deploy.sh`

Builds and uploads the extraction applet from `jobs/02_extract_phenotype_data/`.

```bash
./scripts/job-02/deploy.sh
```

---

## `run_single_job.sh`

Purpose: run a lightweight validation extraction.

Key options:

| Flag | Description | Default |
| --- | --- | --- |
| `--dataset <project:record>` | UK Biobank dataset id | _required_ |
| `--destination <path>` | DNAnexus folder | `/outputs/phenotypes/` |
| `--output-prefix <prefix>` | File prefix | `pd_phenotypes` |
| `--test` | Use `/test_outputs/` + test job name | Off |
| `--dry-run` / `--yes` | Preview / skip prompt | Off |

Outputs (7 files):
- `${prefix}.csv`
- `${prefix}_plink.txt`
- `${prefix}_incident_plink.txt`
- `${prefix}_covariates.txt`
- `${prefix}_summary.txt`
- `${prefix}_data_profile.txt`
- `${prefix}_field_manifest.csv`

---

## `run_all_jobs.sh`

Purpose: full production extraction.

Additional options:

| Flag | Description | Default |
| --- | --- | --- |
| `--destination <path>` | Output folder | `/outputs/phenotypes/` |
| `--job-name <name>` | DNAnexus job name | `prod_phenotype_extraction_v2` |
| `--test` | Use `/test_outputs/` + test job name | Off |

Safety checks:
- Prompts to confirm the latest test run succeeded.
- Requires typing `CONFIRM` for production submissions (unless `--yes` provided).

After submission, monitor with:
```bash
dx find jobs --name 'prod_phenotype_extraction_v2' --created-after=-1h
```

---

## Finding the dataset id

```bash
dx find data --class record --name '*.dataset' --brief
# project-XXXX:record-YYYY  (use this value)
```

Run either script with `--dataset project-XXXX:record-YYYY`.

---

## Validation tips

- For a dry run: add `--dry-run`.
- To use the test bucket, add `--test` (both commands).
- Inspect `${destination}/${prefix}_summary.txt` for quick counts.
- Review `${destination}/${prefix}_data_profile.txt` for completeness.
- Verify PLINK files contain `FID IID PD` columns (use `dx head`).
- When production completes, ensure all 7 artefacts exist in `/outputs/phenotypes/`.
