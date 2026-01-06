# Job 03 · Curate Target Manifests (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- **Gene list (public)**: `data/source/public/druggable_genome_genes.txt` (85 Parkinson’s targets).
- **Gene coordinates (public)**: `data/source/public/druggable_genome_coordinates_hg19.csv`.
- **Cell type catalog (public)**: `data/source/public/cell_types.csv` (11 immune/brain cell types).
- **eQTL catalog (private)**: `data/source/private/eqtl_file_manifest_detailed.csv` (DNAnexus file IDs, generated via `scripts/catalog_eqtl_files.sh`).
- **Reference comparison**: `config.yml -> data.v1_reference.gene_cell_combinations`.
- **Functions**: `functions/normalize_chromosome.R`, `functions/clamp_genomic_window.R`, `functions/harmonize_eqtl_data.R`, `functions/get_gene_coordinates.R`, `functions/generate_manifest.R`.

## 2. Methods / Approach

- **Processing pipeline** (R-based, executed locally via `framework::scaffold()`):
  1. Load gene/cell inputs and eQTL metadata.
  2. Normalise chromosome labels and clamp genomic windows via shared utility functions.
  3. Harmonise eQTL metadata (effect column selection, allele formatting, provenance).
  4. Cross-join genes × cells, attach eQTL file IDs, compute 100 kb windows (clamped to chromosome bounds).
  5. Validate against v1 manifest and generate QC summaries.
- **Tooling**:
  - Uses `data.table`, `dplyr`, `stringr`, `biomaRt`, `readr`, `glue`.
  - Optional notebook workflow under `notebooks/03_curate_target_manifests/`.

## 3. Outputs

- `data/final/public/gene_cell_manifest_v1.0.csv` — 935 gene-cell combinations with metadata (genome build, coordinate windows, DNAnexus eQTL IDs, hashes).
- Manifest QC summaries (stdout/logged) including coverage stats (93% eQTL availability).
- Config updates: `config.yml` references manifest under `data.final.public.gene_cell_manifest`.
- Supporting notebook outputs stored in `results/public/manifest_summary_v1.0.txt`.

## 4. Dependency Notes

- **Runtime**: R 4.4.1 inside repo’s Framework environment (or Job 01 container).
- **External services**: Ensembl BioMart GRCh37 archive (for coordinate retrieval via `biomaRt`).
- **Downstream**: Jobs 04–10 consume manifest for job submission (coordinate windows, file IDs).
- **Scripts**: `scripts/job-04/run_all_jobs.sh` expects manifest path; manifest location configurable via env (`JOB04_MANIFEST`).

## 5. Execution Walkthrough (Current State)

1. `framework::scaffold()` to load functions and config.
2. Source `jobs/03_curate_target_manifests/generate_manifest.R` or run associated notebook (`job-03-complete-summary.qmd`).
3. Run helper scripts for validation (e.g., `notebooks/03_curate_target_manifests/manifest-generation-summary.qmd`).
4. Update `config.yml` / data catalog when regenerating manifest version.
5. Publish summaries via `result_save()` if rerun (currently manual in notebooks).

## 6. Validation Highlights

- Job complete report (`docs/job-03-complete.md`) enumerates:
  - 100% gene coverage, 93% eQTL coverage.
  - All windows clamped within chromosome bounds.
  - Duplicate/alias handling (`PRKN` vs `PARK2`).
- Acceptance criteria document ensures:
  - Manifest reproducibility.
  - MD5 hash tracking for eQTL files.
  - Alignment with legacy gene-cell pairs (100% match).

## 7. Outstanding Questions / Follow-Ups

- Determine cadence for regenerating manifest (e.g., when new eQTL files appear).
- Ensure notebooks capture latest manifest version string and created date automatically.
- Consider packaging manifest QC (coverage, clamping stats) as `result_save()` artefact for reuse in documentation.
