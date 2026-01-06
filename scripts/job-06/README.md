# Job 06 · eQTL Harmonisation

Align eQTL summary statistics to formatted UKBB genotypes and emit weight files.

```bash
source .venv/bin/activate               # required
./scripts/job-06/run_single_job.sh      # one gene/cell combo
./scripts/job-06/run_all_jobs.sh        # batch harmonisation
```

Both scripts support `--dry-run` to preview commands without submitting to DNAnexus.

---

## `deploy.sh`

Rebuilds the harmonisation applet from `jobs/06_eqtl_harmonization/`. Run this whenever code changes.

```bash
./scripts/job-06/deploy.sh
```

---

## `run_single_job.sh`

Purpose: harmonise a single gene/cell combination (default `APOE_Ast` on chr19).

Passing `--test` switches to the `/test_outputs` folders (unless you provide paths explicitly).

Key options:

| Flag | Description | Default |
| --- | --- | --- |
| `--chromosome <1-22|X|Y>` | Chromosome to process | `19` |
| `--gene <symbol>` | Gene symbol | `APOE` |
| `--cell <label>` | Cell type label | `Ast` |
| `--manifest <path>` | Local manifest CSV | `data/final/public/gene_cell_manifest_v1.0.csv` |
| `--genotypes <path>` | Job 05 output folder | `/outputs/formatted_genotypes` |
| `--destination <path>` | Output folder for weights/QC | `/outputs/harmonized_weights` |
| `--instance-type <type>` | DNAnexus compute shape | `mem1_ssd1_v2_x2` |
| `--af-threshold <float>` | Max AF difference | `0.20` |
| `--palindromic-threshold <float>` | Palindromic AF guard | `0.45` |
| `--test` | Use test source/destination (`/test_outputs/...`) | Off |
| `--dry-run` / `--yes` | Preview commands / skip prompt | Off |

The script builds a temporary manifest row (if a local CSV is supplied) and forwards options to `submit_harmonization.R`.

Outputs per combo:
- `{gene}_{cell}_weights.txt`
- `{gene}_{cell}_harmonization_qc.txt`
- Submission log stored under `scripts/logs/harmonization_submission_*.csv`

---

## `run_all_jobs.sh`

Purpose: harmonise full chromosome sets.

Modes:
- **Bulk** (default) – run `submit_harmonization.R` once for `--chromosome`
- **Sequential** – iterate through chromosomes, pausing between submissions for clearer monitoring

Use `--test` when you want to exercise the chr19 subset against the test buckets instead of production locations.

Key options:

| Flag | Description | Default |
| --- | --- | --- |
| `--chromosome <id|all>` | Process all or a single chromosome (`19` auto-enables `--test`) | `all` |
| `--mode <bulk|sequential>` | Submission strategy | `bulk` |
| `--manifest <path>` | Local manifest override | `data/final/public/gene_cell_manifest_v1.0.csv` |
| `--genotypes <path>` | Input PLINK folder from Job 05 | `/outputs/formatted_genotypes` |
| `--destination <path>` | Output folder for harmonised weights | `/outputs/harmonized_weights` |
| `--instance-type <type>` | DNAnexus compute shape | `mem1_ssd1_v2_x2` |
| `--af-threshold <float>` | Max AF difference | `0.20` |
| `--palindromic-threshold <float>` | Palindromic AF guard | `0.45` |
| `--sleep <sec>` | Pause between sequential submissions | `5` |
| `--test` | Restrict to chr19 genes and use test source/destination | Off |
| `--dry-run` / `--yes` | Preview commands / skip prompts | Off |

Production safety:
- A full `--chromosome all` run without `--test` asks you to confirm that chr19 succeeded and requires typing `CONFIRM`.

Outputs:
- Weight/QC files written under `/outputs/harmonized_weights/chr*/`
- Submission logs moved to `scripts/logs/harmonization_submission_*.csv`

---

## Monitoring & QC

- Track jobs: `dx find jobs --name 'harmonize_*' --created-after=-2h`
- Watch job: `dx watch job-XXXX`
- Inspect QC summary:
  ```bash
  dx cat /outputs/harmonized_weights/chr19/APOE_Ast_harmonization_qc.txt
  ```
- Expected QC (per combo):
  - Match rate usually >80%
  - Allele flips/swaps reported
  - AF difference capped by `--af-threshold`

---

## Upstream / downstream

- **Requires** Job 05 outputs for every gene/cell combination you intend to harmonise.
- **Feeds** PRS analysis jobs (weights + QC files consumed downstream).

Always verify chr19 results before opening the floodgates with a full run. Use `--dry-run` whenever you only need to review commands or estimated work.
