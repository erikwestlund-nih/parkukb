# Job 06 · eQTL Harmonization (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- **PLINK variant metadata**: Job 05 outputs (`{gene}_{cell}.bim` plus `.bed/.fam` for allele frequency checks).
- **eQTL summary statistics**: DNAnexus files referenced in manifest (columns include SNP, alleles, beta, SE, p-value; accessed via file IDs).
- **Manifest context**: `data/final/public/gene_cell_manifest_v1.0.csv`.
- **Scripts**:
  - DNAnexus applet spec: `jobs/06_eqtl_harmonization/dxapp.json`.
  - Bash wrapper: `jobs/06_eqtl_harmonization/src/harmonize_eqtl.sh`.
  - R logic: `jobs/06_eqtl_harmonization/resources/harmonize_eqtl.R`.
  - Submission helpers: `scripts/job-06/{deploy,run_single_job,run_all_jobs}.sh`.

## 2. Methods / Approach

- **Processing pipeline**:
  1. Download PLINK BIM + eQTL file for target gene-cell combination.
  2. Execute R harmonisation script (running inside analysis container) to align alleles.
  3. Handle strand flips, allele swaps, palindromic SNPs (frequency checks).
  4. Filter SNPs failing concordance thresholds; produce harmonised weight table.
- **Tooling**:
  - Runs inside Job 01 container (ensures bigsnpr/data.table availability).
  - Uses `snp_match`-style logic (custom coded) to classify concordant/flip cases.
- **Outputs include** QC JSON summarising match/fail counts.

## 3. Outputs

- Harmonised weight file: `/outputs/harmonized_weights/chr{CHR}/{gene}_{cell}_weights.txt`.
- QC summary: `/outputs/harmonized_weights/chr{CHR}/{gene}_{cell}_qc_summary.txt` (allele match stats, SNP counts, frequency deltas).
- Optional diagnostics (logs) downloadable for documentation (no raw genotype/eQTL data stored locally).
- Submission log CSVs (stored locally if captured by helper scripts).

## 4. Dependency Notes

- **Runtime**: Relies on analysis container asset (PLINK2, bigsnpr, data.table).
- **Inputs**: Requires Job 05 outputs + manifest-specified eQTL file IDs (private project).
- **Downstream**: Jobs 07–10 require weight files; QC summaries referenced in cross-method validation (Job 12).
- **Configuration**: Instance type set to `mem1_ssd1_v2_x4` by default (per scripts, verify dxapp).

## 5. Execution Walkthrough (Current State)

1. `./scripts/job-06/deploy.sh` — rebuild applet if code changes.
2. `./scripts/job-06/run_single_job.sh --gene APOE --cell Ast --chromosome 19` — smoke test connection between Job 05 outputs and harmoniser.
3. `./scripts/job-06/run_all_jobs.sh --chromosome 19 --test` — triad validation before scaling.
4. Monitor job statuses via `dx` CLI; store submission CSV in `scripts/logs/`.
5. Download only QC summaries (`*_qc_summary.txt`) for documentation snapshots.

## 6. Validation Highlights

- README emphasises remediation of v1 issues (fabricated alleles, missing strand checks).
- Harmonised weights standardise columns: `SNP`, `CHR`, `POS`, `A1`, `A2`, `BETA`, `SE`, `P`.
- QC summary captures counts of concordant, flipped, dropped SNPs; use as documentation evidence.
- Acceptance criteria include allele frequency concordance (<0.2 absolute difference) and explicit palindromic SNP handling.

## 7. Outstanding Questions / Follow-Ups

- Confirm whether allele frequency source (Job 05 PLINK vs eQTL) is stored in QC output for reproducibility.
- Decide on retention of intermediate diagnostics (json/log) for cross-method QC notebook.
- Ensure scripts capture DNAnexus project path overrides (env variables) for documentation instructions.
