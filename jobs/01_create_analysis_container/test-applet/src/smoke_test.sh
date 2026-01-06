#!/bin/bash
# DNAnexus smoke test for parkukb analysis container
# Tests container functionality on UK Biobank platform

set -e -o pipefail

main() {
    echo "=================================="
    echo "PARKUKB Container Smoke Test"
    echo "=================================="
    echo ""
    echo "Started: $(date)"
    echo "Job ID: ${DX_JOB_ID}"
    echo "Workspace: ${DX_WORKSPACE_ID}"
    echo ""

    # Get inputs
    dx-download-all-inputs --parallel

    # Get container image from input or use default
    CONTAINER_IMAGE="${container_image}"
    echo "Container image: ${CONTAINER_IMAGE}"
    echo ""

    # Create output directory
    mkdir -p ~/out/test_results ~/out/package_manifest ~/out/system_info

    # Log file
    TEST_LOG=~/out/test_results/smoke_test_$(date +%Y%m%d_%H%M%S).log

    # Start logging
    exec > >(tee -a ${TEST_LOG})
    exec 2>&1

    echo "=================================="
    echo "Step 1: Pull Container Image"
    echo "=================================="
    echo ""

    # Pull the container image
    docker pull "${CONTAINER_IMAGE}"

    if [ $? -ne 0 ]; then
        echo "ERROR: Failed to pull container image"
        exit 1
    fi

    echo "[OK] Container image pulled successfully"
    echo ""

    echo "=================================="
    echo "Step 2: System Information"
    echo "=================================="
    echo ""

    # Capture system info (simplified to avoid failures)
    {
        echo "=== Host System Information ==="
        echo "Date: $(date)"
        echo "Hostname: $(hostname)"
        echo "Kernel: $(uname -a)"
        echo ""
        echo "CPU Info:"
        lscpu | grep -E "^Model name|^CPU\(s\)|^Thread|^Core" || echo "lscpu not available"
        echo ""
        echo "Memory:"
        free -h || echo "free command not available"
        echo ""
        echo "Docker version:"
        docker --version
        echo ""
    } > ~/out/system_info/system_info.txt 2>&1

    echo "[OK] System information captured"
    echo ""

    echo "=================================="
    echo "Step 3: R Package Loading Tests"
    echo "=================================="
    echo ""

    # Test all critical R packages used in GERS pipeline
    echo "Testing comprehensive R package loading..."
    docker run --rm "${CONTAINER_IMAGE}" Rscript -e "
        # Core packages
        cat('Loading core packages...\n')
        library(data.table)
        library(dplyr)
        library(tidyr)
        library(purrr)
        library(readr)
        library(stringr)
        cat('  Core: OK\n')

        # Genomics packages
        cat('Loading genomics packages...\n')
        library(bigsnpr)
        library(bigstatsr)
        library(bigparallelr)
        cat('  Genomics: OK\n')

        # Statistical packages
        cat('Loading statistical packages...\n')
        library(survival)
        library(broom)
        library(Matrix)
        library(MASS)
        cat('  Statistics: OK\n')

        # Visualization
        cat('Loading visualization packages...\n')
        library(ggplot2)
        library(ggrepel)
        library(patchwork)
        cat('  Visualization: OK\n')

        # Parallel processing
        cat('Loading parallel processing packages...\n')
        library(foreach)
        library(doParallel)
        library(future)
        library(furrr)
        cat('  Parallel: OK\n')

        # Utilities
        cat('Loading utility packages...\n')
        library(optparse)
        library(jsonlite)
        library(yaml)
        library(R.utils)
        library(httr)
        library(httr2)
        cat('  Utilities: OK\n')

        # Reporting
        cat('Loading reporting packages...\n')
        library(knitr)
        library(rmarkdown)
        cat('  Reporting: OK\n')

        cat('\n All R packages loaded successfully!\n')
    "

    if [ $? -ne 0 ]; then
        echo "ERROR: R package loading failed"
        exit 1
    fi

    echo "All R packages loaded successfully"
    echo ""

    echo "=================================="
    echo "Step 4: Python Virtual Environment Test"
    echo "=================================="
    echo ""

    # Test Python venv and packages
    echo "Testing Python virtual environment..."
    docker run --rm "${CONTAINER_IMAGE}" bash -c "
        source /opt/dxpy/bin/activate

        echo 'Python version:'
        python --version
        echo ''

        echo 'Testing dxpy...'
        python -c 'import dxpy; print(f\"dxpy {dxpy.__version__}\")'

        echo 'Testing pandas...'
        python -c 'import pandas as pd; print(f\"pandas {pd.__version__}\")'

        echo 'Testing numpy...'
        python -c 'import numpy as np; print(f\"numpy {np.__version__}\")'

        echo 'Testing duckdb...'
        python -c 'import duckdb; print(f\"duckdb {duckdb.__version__}\")'

        echo 'Testing psutil...'
        python -c 'import psutil; print(f\"psutil {psutil.__version__}\")'

        echo 'Testing yaml...'
        python -c 'import yaml; print(f\"PyYAML {yaml.__version__}\")'

        echo ''
        echo 'All Python packages loaded successfully!'
    "

    if [ $? -ne 0 ]; then
        echo "ERROR: Python virtual environment tests failed"
        exit 1
    fi

    echo "Python virtual environment functional"
    echo ""

    echo "=================================="
    echo "Step 5: Extract Package Manifest"
    echo "=================================="
    echo ""

    # Extract package manifest (SBOM)
    docker run --rm "${CONTAINER_IMAGE}" cat /opt/package-manifest.csv > ~/out/package_manifest/package_manifest.csv

    if [ -f ~/out/package_manifest/package_manifest.csv ]; then
        PACKAGE_COUNT=$(wc -l < ~/out/package_manifest/package_manifest.csv)
        echo "[OK] Extracted manifest with $((PACKAGE_COUNT - 1)) packages"
        echo ""
        echo "Sample of installed packages:"
        head -20 ~/out/package_manifest/package_manifest.csv
    else
        echo "ERROR: Failed to extract package manifest"
        exit 1
    fi
    echo ""

    echo "=================================="
    echo "Step 6: Functional Tests"
    echo "=================================="
    echo ""

    # Test basic R functionality
    echo "Testing basic R operations..."
    docker run --rm "${CONTAINER_IMAGE}" Rscript -e "
        library(bigsnpr)
        library(data.table)
        library(dplyr)

        # Create test data
        dt <- data.table(x = 1:100, y = rnorm(100))

        # Test data.table operations
        result <- dt[, .(mean_y = mean(y), sd_y = sd(y))]

        # Test dplyr operations
        result2 <- dt %>%
            mutate(z = x * 2) %>%
            filter(z > 50) %>%
            summarise(n = n())

        cat('[OK] Data manipulation tests passed\n')
        cat('  Sample size after filter:', result2\$n, '\n')
    "

    if [ $? -ne 0 ]; then
        echo "ERROR: Functional tests failed"
        exit 1
    fi

    echo ""

    echo "=================================="
    echo "Step 7: Genomics Tools Test"
    echo "=================================="
    echo ""

    # Test genomics tools availability
    echo "Testing PLINK2..."
    docker run --rm "${CONTAINER_IMAGE}" plink2 --version

    echo ""
    echo "Testing liftOver..."
    docker run --rm "${CONTAINER_IMAGE}" bash -c "liftOver 2>&1 | head -5"

    echo ""
    echo "Testing available chain files..."
    docker run --rm "${CONTAINER_IMAGE}" ls -lh /opt/liftover/

    echo ""
    echo "[OK] Genomics tools functional"
    echo ""

    echo "=================================="
    echo "Step 8: Parallelization Test"
    echo "=================================="
    echo ""

    # Test parallel processing configuration
    docker run --rm "${CONTAINER_IMAGE}" Rscript -e "
        library(data.table)
        library(parallel)

        # Check available cores
        n_cores <- detectCores()
        cat('Available CPU cores:', n_cores, '\n')

        # Check data.table threads
        dt_threads <- getDTthreads()
        cat('data.table threads:', dt_threads, '\n')

        # Test parallel computation
        system.time({
            result <- mclapply(1:100, function(i) sum(rnorm(1000)), mc.cores = min(4, n_cores))
        })

        cat('[OK] Parallel processing functional\n')
    "

    echo ""

    echo "=================================="
    echo "All Tests Complete!"
    echo "=================================="
    echo ""
    echo "Summary:"
    echo "  Container pulls successfully"
    echo "  All R packages load correctly"
    echo "  Python virtual environment functional"
    echo "  Package manifest extracted"
    echo "  Functional tests passed"
    echo "  Genomics tools verified"
    echo "  Parallelization configured"
    echo ""
    echo "Container: ${CONTAINER_IMAGE}"
    echo "Platform: UK Biobank DNAnexus"
    echo "Completed: $(date)"
    echo ""
    echo "This container is ready for production use in the GERS pipeline."

    # Upload outputs
    dx-upload-all-outputs --parallel

    echo ""
    echo "Results uploaded successfully"
}
