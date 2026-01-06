# Job 05 · Format Genotypes for PRS

Convert extracted BGENs into PLINK-ready files with QC checks.

```bash
source .venv/bin/activate               # required
./scripts/job-05/run_single_job.sh      # one gene/cell combo
./scripts/job-05/run_all_jobs.sh        # batch formatting
```

All runners support `--dry-run` to preview commands without submitting to DNAnexus.

---

## `deploy.sh`

Build and upload the format-genotypes applet. Run whenever code in `jobs/05_format_genotypes_for_prs/` changes.

```bash
./scripts/job-05/deploy.sh
```

---

## `run_single_job.sh`

Purpose: QC + PLINK formatting for a single gene/cell pair (default `APOE_Ast` on chr19).

Key options:

| Flag | Description | Default |
| --- | --- | --- |
| `--chromosome <1-22|X|Y>` | Chromosome to format | `19` |
| `--gene <symbol>` | Gene symbol | `APOE` |
| `--cell <label>` | Cell type | `Ast` |
| `--manifest <path|file-id>` | Custom manifest (local CSV or dx file id) | `data/final/public/gene_cell_manifest_v1.0.csv` |
| `--source <path>` | Job 04 output folder | `/outputs/extracted_genotypes` |
| `--destination <path>` | Output folder for PLINK/QC | `/outputs/formatted_genotypes` |
| `--test` | Use `/test_outputs` locations unless paths supplied | Off |
| `--dry-run` / `--yes` | Preview commands / skip prompt | Off |

When using a local manifest the script writes a temporary CSV with only the requested gene/cell combination before calling `submit_formatting.R`.

Use `--test` to point at `/test_outputs/extracted_genotypes` and `/test_outputs/formatted_genotypes` unless you explicitly pass `--source`/`--destination`.

Outputs (per combo):
- `.bed/.bim/.fam` PLINK set
- `_freq.afreq` allele frequency file
- `_qc_summary.txt` QC report
- Submission log in `scripts/logs/formatting_submission_*.csv`

---

## `run_all_jobs.sh`

Purpose: format many combinations in bulk or per chromosome.

Modes:
- **Bulk** (default) – single submission covering `--chromosome` (use `all` for production)
- **Sequential** – call `submit_formatting.R` per chromosome, preserving per-chromosome logs and spacing submissions with `--sleep`

When you pass `--test` the script switches to the test subset and writes to `/test_outputs/...` folders (unless you override the paths explicitly).

Key options:

| Flag | Description | Default |
| --- | --- | --- |
| `--chromosome <id|all>` | Process all or a specific chromosome (chr19 auto-enables `--test`) | `all` |
| `--mode <bulk|sequential>` | Submission strategy | `bulk` |
| `--manifest <path|file-id>` | Optional manifest override | none |
| `--source <path>` | Job 04 outputs | `/outputs/extracted_genotypes` |
| `--destination <path>` | Output folder for PLINK/QC | `/outputs/formatted_genotypes` |
| `--test` | Restrict to chr19 genes and use test source/destination | Off |
| `--sleep <sec>` | Pause between sequential submissions | `5` |
| `--dry-run` / `--yes` | Preview commands / skip prompts | Off |

Production safety:
- Submitting `--chromosome all` without `--test` triggers confirmation that the chr19 run passed and requires typing `CONFIRM`.

Outputs:
- PLINK/QC files under `/outputs/formatted_genotypes/chr*/`
- Submission logs written to `scripts/logs/formatting_submission_*.csv`

---

## Monitoring & QC

- Track progress: `dx find jobs --name 'format_*' --created-after=-2h`
- Watch job: `dx watch job-XXXX`
- Review QC summaries:
  ```bash
  dx cat /outputs/formatted_genotypes/chr19/APOE_Ast_qc_summary.txt
  ```
- Check PLINK headers:
  ```bash
  dx head /outputs/formatted_genotypes/chr19/APOE_Ast.bim
  ```

Default QC thresholds (configurable in the underlying R script):
- Minor allele frequency > 0.01
- Hardy–Weinberg p-value > 1e-6
- Variant missingness < 0.05
- Variant IDs standardised to `chr:pos:ref:alt`

---

## Downstream reminder

Job 06 (eQTL harmonisation) consumes the PLINK binaries and `_freq.afreq` files generated here. Ensure every gene/cell combination needed downstream produced the expected outputs before moving forward.
