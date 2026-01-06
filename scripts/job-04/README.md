# Job 04 · Genotype Extraction

Standardised runners for submitting BGEN extraction work to DNAnexus.

```bash
source .venv/bin/activate              # required
./scripts/job-04/run_single_job.sh     # one gene/cell combo
./scripts/job-04/run_all_jobs.sh       # chunked batches across chromosomes
```

Both scripts accept `--dry-run` to preview commands without submitting jobs.

---

## `run_single_job.sh`

Purpose: extract a single gene/cell combination (default `APOE_Ast` on chromosome 19).

Key options:

| Flag | Description | Default |
| --- | --- | --- |
| `--chromosome <1-22|X|Y>` | Target chromosome | `19` |
| `--gene <symbol>` | Gene to extract | `APOE` |
| `--cell <label>` | Cell type label | `Ast` |
| `--manifest <path|file-id>` | Custom manifest (local CSV or DNAnexus file id) | `data/final/public/gene_cell_manifest_v1.0.csv` |
| `--destination <path>` | DNAnexus destination folder | `/outputs/extracted_genotypes` |
| `--test` | Use test destination (`/test_outputs/extracted_genotypes`) | Off |
| `--dry-run` | Print commands only | Off |
| `--yes` | Skip confirmation prompt | Off |

When a local manifest is used, the script builds a temporary manifest containing only the requested gene/cell pair before calling `submit_bgen_extraction.R`.

Outputs (per combo):
- BGEN files in `/outputs/extracted_genotypes/chr{chromosome}/`
- QC files in `/outputs/extracted_genotypes/chr{chromosome}/qc/`
- Submission log `scripts/logs/bgen_extraction_submission_*.csv`

---

## `run_all_jobs.sh`

Purpose: submit extraction jobs in chunked swiss-army-knife batches (default 32 gene/cell combos per job). This drastically reduces job count while keeping per-job commands manageable.

Modes:
- **Bulk** (default) – one invocation of the chunked submitter (use `--chromosome all` for production).
- **Sequential** – iterate over chromosomes individually with a pause between submissions.

Use `--test` to target the test subset (chr19 APOE/AKT2/KEAP1) and automatically write to `/test_outputs/extracted_genotypes/` unless you explicitly pass `--destination`.

Key options:

| Flag | Description | Default |
| --- | --- | --- |
| `--chromosome <id|all>` | Chromosome target (19 auto-enables `--test`) | `all` |
| `--mode <bulk|sequential>` | Submission strategy | `bulk` |
| `--chunk-size <n>` | Gene/cell combos per swiss-army-knife job | `32` |
| `--parallel <n>` | Concurrent extractions inside each batch job | `8` |
| `--instance-type <type>` | DNAnexus instance for batch jobs | `mem1_ssd2_v2_x8` |
| `--destination <path>` | DNAnexus destination folder | `/outputs/extracted_genotypes` |
| `--test` | Restrict to chr19 genes and use test destinations | Auto for chr19 |
| `--sleep <sec>` | Pause between sequential submissions | `5` |
| `--dry-run` / `--yes` | Preview commands / skip prompts | Off |

Production safeguards:
- When `--chromosome all` without `--test`, the script requires acknowledgement that the chr19 test run has already succeeded and asks you to type `CONFIRM`.

Outputs:
- Submission logs written as `scripts/logs/chromosome_chunk_submission_*.csv` (one row per batch job).

---

## Monitoring & Follow-up

- Track jobs: `dx find jobs --name 'extract_*' --created-after=-2h`
- Watch a single job: `dx watch job-XXXX`
- Aggregate QC after completion:
  ```bash
  Rscript jobs/04_extract_bgen_regions/scripts/aggregate_extraction_qc.R --chromosome 19
  ```
- Inspect QC: `dx cat /outputs/extracted_genotypes/chr19/qc/APOE_Ast_extraction_qc.txt`

If you only need a preview of submissions, run scripts with `--dry-run` to see commands without touching DNAnexus.
