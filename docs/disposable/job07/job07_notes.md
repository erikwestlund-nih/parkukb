# Job 07 · PRSice2 Scoring (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- Harmonised weight file from Job 06 (`*_weights.txt`).
- PLINK bed/bim/fam trio from Job 05 (single chromosome shard).
- Metadata parameters: `gene`, `cell_type`, `chromosome`.
- Optional parameters:
  - `prsice_version` (default 2.3.5).
  - Clumping settings: `clump_kb`, `clump_r2`, `clump_p1`, `clump_p2`.
  - `pvalue_thresholds` list.
  - `threads`.
- Applet specification: `jobs/07_rebuild_prsice2_job/dxapp.json`.
- Submission helpers: `scripts/job-07/{deploy,run_single_job,run_all_jobs}.sh`.

## 2. Methods / Approach

- **Execution flow**:
  1. Download weights + PLINK files into DNAnexus job workspace.
  2. Pre-flight R script (`preflight.R`) harmonises SNP IDs, detects duplicates/palindromic alleles, and writes `*_prsice_base.txt` plus QC JSON.
  3. Run PRSice2 binary (downloaded for specified version) to calculate clumping and threshold scores.
  4. Emit per-threshold scores (`.all_score`) and summary table.
- **Toolchain**:
  - Runs inside analysis container (Docker) ensuring PLINK2 and R dependencies.
  - Uses `data.table` and `jsonlite` for preflight diagnostics.
- **Monitoring**: `scripts/logs/prsice2_submission_*.csv` capture job IDs for follow-up.

## 3. Outputs

- `{gene}_{cell}_prsice.all_score` — per-threshold scores.
- `{gene}_{cell}_prsice.summary.tsv` — threshold metrics (SNP counts, betas).
- `{gene}_{cell}_prsice.log` — PRSice2 run log.
- `{gene}_{cell}_matching_qc.json` — allele concordance diagnostics.
- All stored under `/outputs/prsice2_scores/chr{CHR}/`.

## 4. Dependency Notes

- **Runtime**: Depends on Job 01 container for R environment; downloads PRSice2 release at runtime.
- **Inputs**: Requires successfully harmonised weights + formatted genotypes.
- **Downstream**: Feeds Jobs 11–12 (validation) and Job 13 (downstream association).
- **Environment variables**: `JOB07_DESTINATION`, `DX_DEST_PRSICE2`, `JOB07_TEST_DESTINATION`.

## 5. Execution Walkthrough (Current State)

1. `./scripts/job-07/deploy.sh` — package latest code.
2. `./scripts/job-07/run_single_job.sh --gene APOE --cell Ast --chromosome 19` — smoke test (supports `--dry-run`, `--test`).
3. `./scripts/job-07/run_all_jobs.sh --chromosome 19 --test` — triad validation.
4. Monitor via `dx find jobs --name 'prsice2_*'`.
5. Download summary artefacts (`*_summary.tsv`, `*_matching_qc.json`, `*_prsice.log`) only for documentation.

## 6. Validation Highlights

- Preflight QC JSON captures:
  - Total weight SNPs vs PLINK SNPs.
  - Matched SNP count.
  - Palindromic/duplicated SNP removal counts.
  - Potential strand flips.
- README stresses improvements over v1 (chromosome handling, allele validation, download minimisation).
- Acceptance criteria include full allele sanity checks and threshold summary integrity.

## 7. Outstanding Questions / Follow-Ups

- Confirm final destination naming conventions (current default `/outputs/prsice2_scores`).
- Validate that PRSice2 version pin (2.3.5) meets reproducibility requirements; update config if new version adopted.
- Determine location where QC JSON should be archived/publicised (consider Framework `result_save()`).
