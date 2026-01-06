# Job 05 · Format Genotypes for PRS (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- **Required**:
  - Extracted BGEN file from Job 04 (`/outputs/extracted_genotypes/chr{CHR}/{gene}_{cell}.bgen`).
  - Gene-cell manifest row (used to locate BGEN and determine chromosome).
- **CLI parameters** (`submit_formatting.R` / helper scripts):
  - `--chromosome` (single chr or `all`).
  - `--manifest` (path override).
  - `--source` (BGEN source dir).
  - `--destination` (PLINK output dir).
  - QC thresholds: `--maf`, `--hwe`, `--geno`.
  - `--test` (chr19 triad).
- **Scripts**:
  - `jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R`.
  - `scripts/job-05/{deploy,run_single_job,run_all_jobs}.sh`.
  - Main applet logic: `jobs/05_format_genotypes_for_prs/src/format_genotypes.sh`.

## 2. Methods / Approach

- **Execution**:
  - DNAnexus applet pulls Job 04 BGEN file + Dispensed `.sample`.
  - Runs analysis container (`ghcr.io/jhbiostatcenter/parkukb-analysis:2.3`) to execute PLINK2 conversions with QC thresholds.
  - Generates auxiliary QC stats (frequency, missingness, Hardy-Weinberg) and summarises removals.
- **Processing steps**:
  1. Convert BGEN → PLINK binary (`--make-bed`) with ID normalisation `@:#:$r:$a`.
  2. Run `plink2 --freq`, `--missing`, `--hardy` for QC metrics.
  3. Collate counts into `{gene}_{cell}_qc_summary.txt`.
- **Parallelism**: One DNAnexus job per gene-cell combination.

## 3. Outputs

- PLINK trio: `{gene}_{cell}.bed/.bim/.fam` in `/outputs/formatted_genotypes/chr{CHR}/{gene}_{cell}/`.
- QC summaries: `{gene}_{cell}_qc_summary.txt` plus frequency/missingness/HWE tables.
- PLINK logs: `{gene}_{cell}.log`, `{gene}_{cell}_freq.log`, etc. (retained for troubleshooting).
- Submission logs stored locally as `formatting_submission_*.csv`.

## 4. Dependency Notes

- **Runtime**: Depends on Job 01 container (ensures consistent PLINK2/qctool versions).
- **Inputs**: Requires BGEN extracted via Job 04; assumes `.sample` accessible in Dispensed Database.
- **Downstream**: Jobs 06–10 rely on PLINK outputs (allele/harmonisation + scoring).
- **Config knobs**: QC thresholds configurable per run; default MAF 0.01, HWE 1e-6, geno 0.05.

## 5. Execution Walkthrough (Current State)

1. `./scripts/job-05/deploy.sh` — ensures latest container asset referenced in applet.
2. `./scripts/job-05/run_single_job.sh --gene APOE --cell Ast --chromosome 19` — smoke test.
3. `./scripts/job-05/run_all_jobs.sh --chromosome 19 --test` — triad validation.
4. Monitor submissions via logs in `scripts/logs/`.
5. Optional: Run `dx describe <job-id>` to confirm outputs; download only QC summaries for documentation.

## 6. Validation Highlights

- QC summary file enumerates:
  - Initial vs post-QC variant counts.
  - Variants removed per filter (MAF/HWE/missingness).
  - Sample count from `.fam`.
- README emphasises separation from v1 (no fabricated allele data; retains multi-allelic SNPs).
- Acceptance criteria include verifying QC thresholds applied and outputs stored under correct path.

## 7. Outstanding Questions / Follow-Ups

- Ensure container asset ID in `dxapp.json` matches latest GHCR tag (currently 2.3 but asset placeholder references 2.4).
- Decide whether to persist aggregated QC metrics via `result_save()` to ease documentation.
- Confirm whether sample `.sample` files should be preserved alongside PLINK outputs or regenerated downstream.
