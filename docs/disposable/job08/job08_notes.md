# Job 08 · LDpred2 Scoring (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- Harmonised weight file(s) from Job 06 (`*_weights.txt`).
- PLINK bed/bim shards + fam from Job 05 (potentially multiple chromosomes per gene).
- Optional LD reference assets (sparse LD matrices, block maps) passed via `ld_reference_files` or `ld_reference_prefix`.
- Metadata: `gene`, `cell_type`, `chromosomes`, LD hyperparameter grid (`ldpred2_grid`, default `auto`), `num_threads`.
- DNAnexus spec: `jobs/08_rebuild_ldpred2_job/dxapp.json`.
- Submission helpers: `scripts/job-08/{deploy,run_single_job,run_all_jobs}.sh`.

## 2. Methods / Approach

- **Workflow**:
  1. Download all required PLINK shards and weight file(s) into workspace.
  2. Use R preflight routine (inside container) to:
     - Match SNPs via `bigsnpr::snp_match`-style logic.
     - Construct `bigSNP` objects across chromosomes.
     - Impute missing dosages if needed.
  3. Load LD reference (either compute from target PLINK or consume provided matrices).
  4. Run LDpred2-auto (or specified grid) to obtain posterior weights and scores.
  5. Emit diagnostics capturing convergence metrics (posterior h², p causal, ESS, flips).
- **Toolchain**:
  - Analysis container ensures compatible `bigsnpr` (≥1.12.18), `bigstatsr`, `Matrix`, `data.table`.
  - Instance type default: `mem3_ssd1_v2_x32` (per `dxapp.json`).

## 3. Outputs

- `{gene}_{cell}_ldpred2.scores.tsv` — posterior mean PRS per individual.
- `{gene}_{cell}_ldpred2.diagnostics.json` — QC & convergence metrics, match statistics, LD provenance.
- `{gene}_{cell}_ldpred2.runtime.log` — console log.
- Optional `{gene}_{cell}_ldpred2.posterior.rds` (if enabled).
- Stored under `/outputs/ldpred2_scores/chr{CHR}/` (confirm final folder naming convention).

## 4. Dependency Notes

- **Runtime**: Heavy reliance on `bigsnpr`; Job 01 container must include necessary R packages and multi-thread support.
- **Inputs**: Requires Job05/06 outputs + optional LD reference library (likely shared across jobs).
- **Downstream**: Jobs 11–12 for validation; Job 13 for downstream association comparisons.
- **Environment variables**: `DX_DEST_LDPRED2`, `JOB08_DESTINATION`, etc.

## 5. Execution Walkthrough (Current State)

1. `./scripts/job-08/deploy.sh` — ensure latest applet uploaded.
2. `./scripts/job-08/run_single_job.sh --gene APOE --cell Ast --chromosomes 19` — smoke test with chr19 triad (supports `--dry-run`, `--test`).
3. `./scripts/job-08/run_all_jobs.sh --test` — triad validation routing outputs to `/test_outputs/...`.
4. Monitor via `dx find jobs --name 'ldpred2_*'`.
5. Download summary artefacts (`*.scores.tsv`, `*.diagnostics.json`, logs) for documentation (no genotype data).

## 6. Validation Highlights

- Diagnostics JSON expected to include:
  - SNP match counts (kept vs dropped vs flipped).
  - Posterior heritability estimates, convergence status.
  - LD reference metadata (source path, block sizes).
  - Runtime metrics (iterations, seeds).
- README outlines remediation of v1 issues (multi-chromosome handling, dosage imputation, LD reference ignoring).
- Acceptance criteria (docs/acceptance-criteria.md) to be reflected in notebook summary.

## 7. Outstanding Questions / Follow-Ups

- Finalise LD reference strategy (shared asset vs on-the-fly compute) for documentation clarity.
- Confirm path conventions for outputs when multiple chromosomes included (are files per gene or per chromosome?).
- Evaluate whether posterior `.rds` should be retained systematically for QA or optional cleanup.
