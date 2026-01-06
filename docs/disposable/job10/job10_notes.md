# Job 10 · PRS-CS Scoring (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- Harmonised weight file from Job 06 (`*_weights.txt`).
- PLINK bed/bim shards + fam from Job 05.
- Optional LD reference panels (PLINK or PRS-CS format) passed via `ld_reference_files` / `ld_reference_dir`.
- Metadata parameters: `gene`, `cell_type`, `chromosomes`, `phi_grid`, `use_auto` (default TRUE), `num_threads`.
- DNAnexus spec: `jobs/10_rebuild_prscs_job/dxapp.json`.
- Submission helpers: `scripts/job-10/{deploy,run_single_job,run_all_jobs}.sh`.

## 2. Methods / Approach

- **Workflow**:
  1. Harmonise SNPs between weight file and target PLINK genotypes (reuse shared utilities).
  2. Prepare PRS-CS input files (summary stats, LD reference path, sample size metadata).
  3. Execute PRS-CS or PRS-CS-auto within analysis container (Python environment).
  4. Convert posterior betas to per-individual scores and summarise diagnostics.
- **Toolchain**:
  - Analysis container includes Python environment with `prscs.py`, numpy, scipy, pandas.
  - Instance type default `mem3_ssd1_v2_x32` to accommodate Python/LD reference workloads.
- **Modes**:
  - `use_auto=true` → PRS-CS-auto with automated phi tuning.
  - `use_auto=false` → iterate over `phi_grid` values (comma-separated).

## 3. Outputs

- `{gene}_{cell}_prscs.scores.tsv` — posterior scores (auto or grid).
- `{gene}_{cell}_prscs.diagnostics.json` — phi settings, convergence metrics, allele match stats.
- `{gene}_{cell}_prscs.runtime.log` — Python stdout/stderr.
- Optional `{gene}_{cell}_prscs.betas.rds` (if retained).
- Stored under `/outputs/prscs_scores/chr{CHR}/` (confirm production path).

## 4. Dependency Notes

- **Runtime**: Requires Job 01 container to provide Python dependencies + R utilities for harmonisation.
- **Inputs**: Depends on Jobs 05 and 06; LD reference asset management similar to Jobs 08/09.
- **Downstream**: Jobs 11–12 for validation, Job 13 for downstream analyses.
- **Environment variables**: `DX_DEST_PRSCs`, `JOB10_DESTINATION`, phi defaults set in helper scripts if needed.

## 5. Execution Walkthrough (Current State)

1. `./scripts/job-10/deploy.sh` — update applet in DNAnexus.
2. `./scripts/job-10/run_single_job.sh --gene APOE --cell Ast --chromosomes 19` — smoke test (supports `--dry-run`, `--test`).
3. `./scripts/job-10/run_all_jobs.sh --test` — triad validation.
4. Monitor via `dx find jobs --name 'prscs_*'`.
5. Download summary artefacts (`*.scores.tsv`, `*.diagnostics.json`, logs) for documentation (no genotype downloads).

## 6. Validation Highlights

- Diagnostics JSON should capture:
  - Phi values evaluated (or auto-inferred).
  - Convergence indicators and shrinkage stats.
  - Allele harmonisation counts, dropped SNPs.
- README emphasises improved reproducibility vs v1 (consistent LD references, proper allele handling).
- Acceptance criteria include verifying phi grid coverage, reproducible configuration, and diagnostic completeness.

## 7. Outstanding Questions / Follow-Ups

- Decide on default LD reference panel (UKBB-specific vs 1000G) for production runs.
- Determine whether beta artefacts should be retained to support re-scoring downstream.
- Align phi defaults with scientific recommendations; ensure documentation highlights tested settings.
