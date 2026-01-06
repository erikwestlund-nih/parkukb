# Software & Documentation

## Local Development
- Docker 20.10+ for building containers
- GitHub Container Registry (GHCR) for image hosting

## Container Contents
- R 4.4.1 with bigsnpr, bigstatsr, data.table, tidyverse, survival
- Python 3 with dxpy, pandas, numpy, duckdb in /opt/dxpy venv
- PLINK2, liftOver for genomics workflows

## Package Version Requirements

### bigsnpr
Jobs 08 (LDpred2), 09 (Lassosum), and 10 (PRS-CS) require bigsnpr >= 1.12.18 for proper API compatibility.

The Dockerfile explicitly upgrades bigsnpr to the latest CRAN version to address API changes between versions 1.12.15 and 1.12.21:

- snp_fastImputeSimple() parameter changes
- snp_ldpred2_auto() now uses df_beta instead of info_snp
- big_counts() matrix indexing updates
- snp_lassosum2() parameter signature changes

See scripts/JOBS_8_9_10_FIXES_APPLIED.md for detailed API compatibility issues and resolutions.

## DNAnexus Platform
- Container pulled directly from GHCR
- Test applet validates functionality before production use

## Documentation
- Docker - https://docs.docker.com/engine/
- DNAnexus Containers - https://documentation.dnanexus.com/developer/container-support
- bigsnpr - https://privefl.github.io/bigsnpr/
