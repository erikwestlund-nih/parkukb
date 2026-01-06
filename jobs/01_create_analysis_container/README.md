# Job 01: Container Testing

Tests the analysis container on UK Biobank DNAnexus platform.

## Overview

This job verifies the containerized environment works correctly on UKBB before using it in the analysis pipeline.

**Workflow:**
1. Build container locally with `scripts/build-container.sh`
2. Push to GHCR (GitHub Container Registry)
3. Test on UKBB with this job's test-applet

The container is built locally, not on UKBB. DNAnexus jobs pull it directly from GHCR.

## Quick Start

### 1. Build Container Locally

```bash
# From project root
./scripts/build-container.sh --version 2.0 --push
```

### 2. Test on UKBB Platform

```bash
# Build and upload the test applet
cd jobs/01_create_analysis_container/test-applet
dx build -f .

# Run smoke test
dx run parkukb_container_smoke_test \
  -icontainer_image="ghcr.io/jhbiostatcenter/parkukb-analysis:2.0" \
  --wait
```

### 3. Use in Analysis Jobs

```bash
# In any downstream job's bash script:
docker pull ghcr.io/jhbiostatcenter/parkukb-analysis:2.0
docker run --rm -v /work:/work ghcr.io/jhbiostatcenter/parkukb-analysis:2.0 Rscript analysis.R
```

This direct-pull pattern is proven at scale (869 successful v1 production runs).

## What the Test Validates

The test-applet comprehensively validates the container on UKBB:

1. **Container pull** - Verifies GHCR access from DNAnexus
2. **R packages** - Loads all genomics packages (bigsnpr, data.table, tidyverse, survival, etc.)
3. **Python venv** - Tests dxpy, pandas, numpy, duckdb in /opt/dxpy venv
4. **Genomics tools** - Verifies PLINK2, liftOver availability
5. **Parallelization** - Tests multi-core processing configuration
6. **Functional tests** - Runs actual data manipulation operations
7. **Package manifest** - Extracts SBOM for version tracking

## Local Container Build

For local development and testing before pushing to GHCR:

```bash
# Build from this job directory (runs smoke tests by default)
cd jobs/01_create_analysis_container
./build.sh --version 2.0

# Re-run smoke tests without rebuilding
REGISTRY=ghcr.io/jhbiostatcenter IMAGE_NAME=parkukb-analysis VERSION=2.0 \
  docker compose --profile test run --rm test

# From project root: build and push in one step
./scripts/build-container.sh --version 2.0 --push
```

## Test Results

After running the test applet, download results:

```bash
# Get job ID from dx run output
dx download <job-id>:smoke_test_*.log
dx download <job-id>:package_manifest.csv
dx download <job-id>:system_info.txt
```

The smoke test validates:
- Container pulls from GHCR
- All R packages load
- Python venv functional
- Genomics tools accessible
- Parallel processing configured

## Directory Structure

```
jobs/01_create_analysis_container/
├── README.md              # This file
├── Dockerfile             # Container definition
├── docker-compose.yml     # Local development setup
├── build.sh               # Build script
├── run.sh                 # Interactive shell
├── requirements.txt       # Python dependencies
├── docs/
│   ├── science.md         # Scientific rationale
│   ├── software.md        # Software documentation
│   ├── acceptance-criteria.md  # Success criteria
│   ├── todo.md            # Tasks
│   └── issues.md          # Known issues
└── test-applet/           # UKBB test job
    ├── dxapp.json
    ├── src/smoke_test.sh
    └── README.md
```

## Documentation

- `README.md` - This file (overview)
- `test-applet/README.md` - UKBB testing details
- `docs/science.md` - Why containerization matters
- `docs/acceptance-criteria.md` - What success looks like
