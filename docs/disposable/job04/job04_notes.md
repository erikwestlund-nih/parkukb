# Job 04 · Extract BGEN Regions (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- **Manifest**: `data/final/public/gene_cell_manifest_v1.0.csv` (chromosome, window_start/end, DNAnexus paths).
- **DNAnexus source files**: `/Bulk/Imputation/UKB imputation from genotype/ukb22828_c{CHR}_b0_v3.bgen` and `.bgi` / `.sample`.
- **Configuration knobs** (CLI flags in `submit_bgen_extraction.R`):
  - `--chromosome` (single chr or `all`).
  - `--test` (restrict to APOE/AKT2/KEAP1 triad on chr19).
  - `--destination` (default `/outputs/extracted_genotypes`).
  - `--instance-type` (default `mem1_ssd2_v2_x8`).
  - `--dry-run`.
- **Scripts**:
  - `jobs/04_extract_bgen_regions/scripts/submit_bgen_extraction.R`.
  - `scripts/job-04/run_single_job.sh`, `run_all_jobs.sh`.
  - Monitoring helpers: `scripts/job-04/README.md`, `jobs/04_extract_bgen_regions/scripts/monitor_extraction.sh`.

## 2. Methods / Approach

- **Execution pattern**:
  - For each gene-cell combination, submit swiss-army-knife job with inline `qctool` command to slice the BGEN window.
  - Use manifest-provided window start/end (±100 kb) with zero-padded chromosome for coordinate ranges.
- **Toolchain**:
  - DNAnexus swiss-army-knife app (Ubuntu base, includes `qctool` and `bgenix`).
  - `qctool` command extracts BGEN region and writes QC log.
  - QC details captured in per-job text files (`qc/{gene}_{cell}_extraction_qc.txt`).
- **Safeguards**:
  - File size thresholds (<100 KB, >500 MB) flagged in QC output.
  - Submission log aggregator writes `bgen_extraction_submission_*.csv` (stored under `scripts/logs/`).

## 3. Outputs

- Extracted BGEN files per combination: `/outputs/extracted_genotypes/chr{CHR}/{gene}_{cell}.bgen`.
- Corresponding sample files (if produced) and QC text files under `/outputs/extracted_genotypes/chr{CHR}/qc/`.
- Submission log CSVs (local) capturing job IDs and status.
- Optional aggregated QC summaries via `scripts/aggregate_extraction_summaries.R`.

## 4. Dependency Notes

- **Runtime**: DNAnexus swiss-army-knife (no custom container); relies on platform access to Dispensed Database.
- **Inputs**: Manifest alignment critical — rely on Job 03 output; environment variables (`JOB04_MANIFEST`, `DX_DEST_EXTRACT`).
- **Downstream**: Job 05 consumes generated BGEN files; log/QC outputs referenced in documentation.
- **Credentials**: DNAnexus project ID required; script uses `dx` CLI and expects authenticated session.

## 5. Execution Walkthrough (Current State)

1. Activate virtualenv & ensure `dx` login (`require_virtualenv` + `require_dx_cli` in helper scripts).
2. `./scripts/job-04/run_single_job.sh --gene APOE --cell Ast --chromosome 19` (defaults to test triad).
3. For batched run: `./scripts/job-04/run_all_jobs.sh --chromosome 19 --test` (or `--chromosome all` for production).
4. Monitor submissions: `jobs/04_extract_bgen_regions/scripts/monitor_extraction.sh bgen_extraction_submission_<timestamp>.csv`.
5. Aggregate QC: `Rscript scripts/aggregate_extraction_summaries.R --log scripts/logs/<submission>.csv` (generates high-level summaries without downloading BGEN payloads).

## 6. Validation Highlights

- README emphasises separation of concerns: extraction only, no formatting/harmonisation.
- QC files record:
  - Gene/cell/chromosome.
  - Window coordinates.
  - Destination path.
  - File size and warnings.
- Known improvements over v1 documented (shell wrapper fix, genuine genotype extraction, chord region coverage).
- Testing to date: chr19 triad successful (<£1 total cost, <2 hours per chromosome estimated).

## 7. Outstanding Questions / Follow-Ups

- Confirm final destination structure for production (public vs test buckets) before documentation snapshots.
- Evaluate whether to persist aggregated QC reports via `result_save()` for easier notebook inclusion.
- Ensure sample files (`.sample`) handling is consistent (currently re-downloaded each job; confirm retention).
