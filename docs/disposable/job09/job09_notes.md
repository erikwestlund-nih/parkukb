# Job 09 · Lassosum Scoring (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- Harmonised weight file from Job 06 (`*_weights.txt`).
- PLINK bed/bim shards + fam from Job 05 (allow multiple chromosomes).
- Optional LD reference assets (lassosum-compatible) supplied via `ld_reference_files` / `ld_reference_dir`.
- Metadata parameters: `gene`, `cell_type`, `chromosomes`, lambda grid (`lambda_grid`), shrinkage grid (`s_grid`), optional `effective_sample_size`, `num_threads`.
- DNAnexus spec: `jobs/09_rebuild_lassosum_job/dxapp.json`.
- Submission helpers: `scripts/job-09/{deploy,run_single_job,run_all_jobs}.sh`.

## 2. Methods / Approach

- **Workflow**:
  1. Load PLINK shards and weight file(s) into job workspace.
  2. Harmonise SNPs using `bigsnpr::snp_match`-style logic (leveraging container utilities).
  3. Run `lassosum2` across lambda × s grid (configurable).
  4. Produce per-grid scores and optional beta matrices.
- **Toolchain**:
  - Analysis container supplies R packages (`bigsnpr`, `lassosum`, `glmnet`, `data.table`).
  - Instance type default `mem3_ssd1_v2_x32` to accommodate matrix operations.
- **Safeguards**:
  - Diagnostics JSON to capture grid metadata, convergence, variant retention stats.

## 3. Outputs

- `{gene}_{cell}_lassosum.scores.tsv` — scores per lambda/s.
- `{gene}_{cell}_lassosum.diagnostics.json` — grid diagnostics, allele match counts, QC metrics.
- `{gene}_{cell}_lassosum.runtime.log` — console log.
- Optional `{gene}_{cell}_lassosum.betas.rds` — coefficient matrix.
- Stored under `/outputs/lassosum_scores/chr{CHR}/` (confirm final naming).

## 4. Dependency Notes

- **Runtime**: Dependent on Job 01 container (for consistent R toolchain).
- **Inputs**: Requires outputs from Jobs 05 and 06; optional LD references if using external matrices.
- **Downstream**: Jobs 11–12 for cross-method QC; Job 13 for downstream associations.
- **Environment variables**: `DX_DEST_LASSOSUM`, `JOB09_DESTINATION`, etc.

## 5. Execution Walkthrough (Current State)

1. `./scripts/job-09/deploy.sh` — update DNAnexus applet.
2. `./scripts/job-09/run_single_job.sh --gene APOE --cell Ast --chromosomes 19` — smoke test (supports `--dry-run`, `--test`).
3. `./scripts/job-09/run_all_jobs.sh --test` — triad validation.
4. Monitor jobs via `dx find jobs --name 'lassosum_*'`.
5. Download summary artefacts only (`*.scores.tsv`, `*.diagnostics.json`, logs) for documentation.

## 6. Validation Highlights

- Diagnostics expected to detail:
  - Number of lambda/s combos evaluated.
  - SNP retention/dropping reasons.
  - Effective sample size used (if provided).
  - Runtime + iteration counts.
- Acceptance criteria (docs/acceptance-criteria.md) emphasise allele harmonisation fidelity and reproducible grid definitions.

## 7. Outstanding Questions / Follow-Ups

- Finalise default lambda/s grids for production vs testing; document rationale.
- Confirm whether beta matrices should be retained long-term or pruned to save storage.
- Determine LD reference provisioning (shared asset vs compute on demand) for reproducibility notes.
