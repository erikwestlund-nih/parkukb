# Data Analysis Project

A data analysis project built with the Framework R package.

## Project Structure

```
.
├── data/
│   ├── source/         # Raw data (public/private)
│   ├── in_progress/    # Working datasets
│   ├── final/          # Finalized datasets
│   └── scratch/        # Temporary files
├── notebooks/          # Analysis notebooks
├── scripts/            # Analysis scripts
├── functions/          # Custom R functions
├── results/            # Outputs (public/private)
├── docs/               # Documentation
├── resources/          # Additional materials
├── config.yml          # Project configuration
└── scaffold.R          # Initialization script
```

## Data Sources

### Processed eQTL Data

The pipeline uses preprocessed eQTL summary statistics with hg19/GRCh37 coordinates (required for UK Biobank genotype compatibility). These processed files are available at [TBD: OneDrive/shared storage location].

**Provenance:**

- **Raw data**: PsychENCODE brain eQTL (hg38/GRCh38 coordinates)
- **Processing**: Coordinate conversion hg38 to hg19 using UCSC liftOver
- **Processing script**: `scripts/generate_lifted_eqtl_files.R` (one-time execution)
- **Output**: 349 gene-cell combination files in `data/source/public/eqtl_processed/`
- **Manifest**: `processing_manifest.csv` with MD5 hashes and liftOver success rates

**Regenerating processed files** (if needed):

```bash
# Prerequisites: Install UCSC liftOver binary
# macOS:
curl -o ~/bin/liftOver http://hgdownload.soe.ucsc.edu/admin/exe/macOSX.x86_64/liftOver
chmod +x ~/bin/liftOver

# Linux:
curl -o ~/bin/liftOver http://hgdownload.soe.ucsc.edu/admin/exe/linux.x86_64/liftOver
chmod +x ~/bin/liftOver

# Ensure ~/bin is in your PATH
export PATH="$HOME/bin:$PATH"

# Run processing (parallelized, uses all CPU cores)
Rscript scripts/generate_lifted_eqtl_files.R
```

See `scripts/generate_lifted_eqtl_files.R` for full documentation of the processing workflow.

## Job 03 Workflow (Gene / eQTL Manifests)

Job 03 is a **local** process comprised of two parts:

1. **eQTL preparation (local R scripts)**
   - Place the raw cell-type eQTL archives in `data/source/private/eqtl_data/`.
   - Run `Rscript scripts/process_all_remaining_eqtl_files.R` to liftOver (hg38→hg19), reformat, and write gene×cell files under `data/source/public/eqtl_processed/` plus `processing_manifest.csv`.
   - Optional QA helpers:
     - `Rscript scripts/test_eqtl_processing.R` (small subset sanity check)
     - `Rscript scripts/audit_eqtl_files.R` / `scripts/regenerate_eqtl_summary.R`
   - Upload the processed outputs to DNAnexus and execute `scripts/catalog_eqtl_files.sh` **on the platform** to capture file IDs (this writes `eqtl_file_manifest_detailed.csv` and a summary report).

2. **Manifest notebooks (documentation / QC)**
   - `notebooks/03_curate_target_manifests/manifest-generation-summary.qmd`
   - `notebooks/03_curate_target_manifests/eqtl-processing-summary.qmd`
   - `notebooks/03_curate_target_manifests/job-03-complete-summary.qmd`

The notebooks assume step (1) has completed; they do not execute the liftOver or catalog logic themselves.

## Quick Start

```r
library(framework)
scaffold()              # Load environment
make_notebook("analysis")  # Create new notebook
```

## Configuration

Edit `config.yml` to customize:
- Data sources and connections
- Required packages
- Directory paths

Cache directory (`data/cached/`) is created automatically on first use.

## Analysis Container

- Container build assets live in `jobs/01_create_analysis_container` with full documentation in that directory.
- Build and test the analysis image locally with:

  ```bash
  BUILD_ASSUME_YES=true ./scripts/build-container-local.sh --version 1.0.0 --skip-tests
  ```

- Images are tagged with the explicit version only; add `--tag-latest` when you intentionally want to repoint the shared `latest` alias.
- Builds always target `linux/amd64`; on Apple Silicon you'll see a cross-build notice and the PLINK2 smoke test emits a warning because AVX2 is unavailable during build-time emulation.
- The build installs all required R packages for genomics work (e.g. `bigsnpr`, `bigstatsr`, `data.table`, tidyverse, `survival`, `renv`) and the Python toolchain we rely on (`dxpy`, `pandas`, `numpy`, `duckdb`, `psutil`, `PyYAML`, `python-dateutil`, `crc32c`, `urllib3`).
- Run automated smoke tests after the build with `REGISTRY=ghcr.io/<org> IMAGE_NAME=parkukb-analysis VERSION=<tag> docker compose --profile test run --rm test` from `jobs/01_create_analysis_container/` (the build scripts run this automatically).
- For production images on DNAnexus/UKBB, follow the workflow in `jobs/01_create_analysis_container/build-workflow.md` or use `./build.sh` from that directory.
