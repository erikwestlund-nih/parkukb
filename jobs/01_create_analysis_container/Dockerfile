# Docker image for UKBB Parkinson's genomic analysis
# Multi-stage build for reproducibility and provenance tracking
# Based on rocker/r-ver for stability with explicit version pinning

# Build arguments for versioning
ARG R_VERSION=4.4.1
ARG BUILD_DATE
ARG VCS_REF
ARG VERSION=1.0.0
ARG PLINK_VERSION=v2.0.0-a.6.25
ARG PLINK_ARCH=linux_avx2

# Stage 1: Base system dependencies
FROM rocker/r-ver:${R_VERSION} AS base

# Metadata labels following OCI image spec
ARG BUILD_DATE
ARG VERSION
ARG VCS_REF
LABEL org.opencontainers.image.created="${BUILD_DATE}"
LABEL org.opencontainers.image.authors="Erik Westlund <ewestlund@jhu.edu>"
LABEL org.opencontainers.image.url="https://github.com/erikwestlund/parkukb_v2"
LABEL org.opencontainers.image.source="https://github.com/erikwestlund/parkukb_v2"
LABEL org.opencontainers.image.version="${VERSION}"
LABEL org.opencontainers.image.revision="${VCS_REF}"
LABEL org.opencontainers.image.vendor="Johns Hopkins Bloomberg School of Public Health"
LABEL org.opencontainers.image.title="UKBB Parkinson's GERS Analysis Container"
LABEL org.opencontainers.image.description="Reproducible analysis environment for UK Biobank Parkinson's genomic studies"

# Install system dependencies required by R packages and genomics tools
# Organized by category for clarity
RUN apt-get update && apt-get install -y --no-install-recommends \
    # Build tools
    build-essential \
    gfortran \
    cmake \
    git \
    # Network and download tools
    wget \
    curl \
    ca-certificates \
    # R package system dependencies
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libfontconfig1-dev \
    libcairo2-dev \
    libxt-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libfreetype6-dev \
    libpng-dev \
    libtiff5-dev \
    libjpeg-dev \
    libsqlite3-dev \
    libgit2-dev \
    # Math libraries for statistical computing
    libgmp-dev \
    libmpfr-dev \
    libudunits2-dev \
    # Spatial analysis libraries (if needed)
    libgdal-dev \
    libgeos-dev \
    libproj-dev \
    # Compression libraries
    zlib1g-dev \
    libbz2-dev \
    liblzma-dev \
    libzstd-dev \
    # Python for DNAnexus CLI
    python3 \
    python3-pip \
    python3-venv \
    # Parallel processing tools
    parallel \
    # Text processing
    jq \
    # Archive utilities
    unzip \
    # Clean up to reduce image size
    && rm -rf /var/lib/apt/lists/*

# Set CRAN mirror and configure R
ENV CRAN_MIRROR=https://cloud.r-project.org/
ENV R_LIBS_USER=/usr/local/lib/R/site-library

# Configure parallel make for faster package compilation
# Will be overridden at runtime based on available cores
RUN echo "MAKEFLAGS = -j$(nproc)" >> /usr/local/lib/R/etc/Makeconf

# Install DNAnexus CLI tools in a virtual environment and required Python packages
RUN python3 -m venv /opt/dxpy && \
    /opt/dxpy/bin/pip install --no-cache-dir --upgrade pip

# Copy pinned Python dependencies and install them into the virtual environment
COPY jobs/01_create_analysis_container/requirements.txt /tmp/python-requirements.txt
RUN /opt/dxpy/bin/pip install --no-cache-dir -r /tmp/python-requirements.txt && \
    rm -f /tmp/python-requirements.txt

# Add dxpy to PATH
ENV PATH="/opt/dxpy/bin:${PATH}"

# Stage 2: R package installation base
FROM base AS r-packages-base

# Install renv for reproducible package management
RUN R -e "install.packages('renv', repos='${CRAN_MIRROR}')"

# Install pak for faster package installation
RUN R -e "install.packages('pak', repos='${CRAN_MIRROR}')"

# Install critical base packages that are dependencies for many others
# These are installed separately to leverage Docker layer caching
RUN R -e "pak::pkg_install(c('Rcpp', 'RcppArmadillo', 'RcppEigen'), ask = FALSE)"

# Install BiocManager for Bioconductor packages
RUN R -e "pak::pkg_install('BiocManager', ask = FALSE)"

# Stage 3: Core tidyverse and data manipulation
FROM r-packages-base AS r-packages-tidy

# Install tidyverse foundation packages in logical order
# Installing individually allows better layer caching
RUN R -e "pak::pkg_install(c('rlang', 'vctrs', 'cli', 'glue'), ask = FALSE)"
RUN R -e "pak::pkg_install(c('pillar', 'tibble'), ask = FALSE)"
RUN R -e "pak::pkg_install(c('dplyr', 'tidyr', 'purrr'), ask = FALSE)"
RUN R -e "pak::pkg_install(c('readr', 'stringr', 'forcats', 'lubridate'), ask = FALSE)"

# Install data.table (critical for genomics work)
RUN R -e "pak::pkg_install('data.table', ask = FALSE)"

# Install R.utils for compressed file handling
RUN R -e "pak::pkg_install('R.utils', ask = FALSE)"

# Stage 4: Visualization and reporting
FROM r-packages-tidy AS r-packages-viz

# Install ggplot2 and extensions
RUN R -e "pak::pkg_install(c('scales', 'gtable', 'isoband'), ask = FALSE)"
RUN R -e "pak::pkg_install(c('ggplot2', 'ggrepel', 'patchwork'), ask = FALSE)"

# Install Quarto CLI
# Get latest stable version from GitHub
RUN wget -q -O /tmp/quarto.deb \
    https://github.com/quarto-dev/quarto-cli/releases/download/v1.6.40/quarto-1.6.40-linux-amd64.deb && \
    dpkg -i /tmp/quarto.deb && \
    rm /tmp/quarto.deb

# Install reporting packages
RUN R -e "pak::pkg_install(c('knitr', 'rmarkdown', 'quarto'), ask = FALSE)"
RUN R -e "pak::pkg_install(c('DT', 'htmltools'), ask = FALSE)"

# Stage 5: Statistical and genomics packages
FROM r-packages-viz AS r-packages-stats

# Install statistical packages
RUN R -e "pak::pkg_install(c('broom', 'survival', 'Matrix', 'MASS'), ask = FALSE)"

# Install lassosum pipeline dependencies early to fail fast
RUN R -e "pak::pkg_install('glmnet', ask = FALSE)"
RUN git clone https://github.com/tshmak/lassosum.git /tmp/lassosum && \
    sed -i 's/-Werror=format-security//g' /tmp/lassosum/src/Makevars && \
    perl -0pi -e 's/Rf_error\(CHAR\(rcpp_msgSEXP_gen\)\);/Rf_error("%s", CHAR(rcpp_msgSEXP_gen));/g' /tmp/lassosum/src/RcppExports.cpp && \
    R CMD INSTALL /tmp/lassosum && \
    rm -rf /tmp/lassosum

# Install parallel processing packages
RUN R -e "pak::pkg_install(c('foreach', 'doParallel', 'future', 'furrr'), ask = FALSE)"

# Install bigstatsr ecosystem (foundation for bigsnpr)
RUN R -e "pak::pkg_install(c('bigassertr', 'bigparallelr', 'bigutilsr'), ask = FALSE)"
RUN R -e "pak::pkg_install('bigstatsr', ask = FALSE)"

# Install bigsnpr (core genomics package)
# IMPORTANT: Jobs 08-10 require bigsnpr >= 1.12.18 for proper API compatibility
# The pak::pkg_install will get the latest available version from CRAN
RUN R -e "pak::pkg_install('bigsnpr', ask = FALSE)"

# Explicitly update bigsnpr to ensure we have the latest version
# This addresses API compatibility issues with LDpred2, lassosum2, and PRS-CS jobs
# See: scripts/JOBS_8_9_10_FIXES_APPLIED.md for details on API changes
RUN R -e "pak::pkg_install('bigsnpr', upgrade = TRUE, ask = FALSE)"

# Install additional genomics-related packages
RUN R -e "pak::pkg_install(c('genetics', 'GenABEL'), ask = FALSE)" || true

# Stage 6: Utility and workflow packages
FROM r-packages-stats AS r-packages-utils

# Install command-line argument parsing
RUN R -e "pak::pkg_install('optparse', ask = FALSE)"

# Install file I/O packages
RUN R -e "pak::pkg_install(c('jsonlite', 'yaml', 'openxlsx', 'readxl'), ask = FALSE)"

# Install network/API packages
RUN R -e "pak::pkg_install(c('httr', 'httr2', 'curl', 'jsonlite'), ask = FALSE)"

# Install development tools
RUN R -e "pak::pkg_install(c('remotes', 'devtools'), ask = FALSE)"

# Stage 7: Genomics tools and utilities
FROM r-packages-utils AS genomics-tools

# Download and install PLINK 2.0 (if needed for validation)
ARG PLINK_VERSION
ARG PLINK_ARCH
RUN wget -q -O /tmp/plink2.zip \
    "https://github.com/chrchang/plink-ng/releases/download/${PLINK_VERSION}/plink2_${PLINK_ARCH}.zip" && \
    mkdir -p /tmp/plink2 && \
    unzip -q /tmp/plink2.zip -d /tmp/plink2 && \
    mv /tmp/plink2/plink2 /usr/local/bin/plink2 && \
    chmod +x /usr/local/bin/plink2 && \
    if [ -f /tmp/plink2/vcf_subset ]; then mv /tmp/plink2/vcf_subset /usr/local/bin/vcf_subset && chmod +x /usr/local/bin/vcf_subset; fi && \
    rm -rf /tmp/plink2 /tmp/plink2.zip

# Download and install liftOver for coordinate conversion
RUN wget -O /usr/local/bin/liftOver \
    https://hgdownload.cse.ucsc.edu/admin/exe/linux.x86_64/liftOver && \
    chmod +x /usr/local/bin/liftOver

# Download commonly used chain files for genome builds
RUN set -eu; \
    mkdir -p /opt/liftover && \
    cd /opt/liftover && \
    for url in \
        https://hgdownload.cse.ucsc.edu/goldenPath/hg19/liftOver/hg19ToHg38.over.chain.gz \
        https://hgdownload.cse.ucsc.edu/goldenPath/hg38/liftOver/hg38ToHg19.over.chain.gz; do \
        wget -q "$url" || echo "Warning: could not download ${url}" >&2; \
    done

# Download qctool2 for BGEN file manipulation (UK Biobank format)
RUN wget -O /tmp/qctool.tgz \
    https://www.well.ox.ac.uk/~gav/resources/qctool_v2.2.0-CentOS_Linux7.8.2003-x86_64.tgz && \
    tar -xzf /tmp/qctool.tgz -C /tmp && \
    mv /tmp/qctool_v2.2.0-CentOS_Linux7.8.2003-x86_64/qctool /usr/local/bin/ && \
    chmod +x /usr/local/bin/qctool && \
    rm -rf /tmp/qctool* || echo "qctool download may have failed, continuing..."

# Bundle PRSice2 binary (v2.3.5) for PRS scoring jobs
ARG PRSICE_VERSION=2.3.5
RUN set -eu; \
    mkdir -p /opt/prsice && \
    cd /opt/prsice && \
    wget -q "https://github.com/choishingwan/PRSice/releases/download/${PRSICE_VERSION}/PRSice_linux.zip" && \
    unzip -q PRSice_linux.zip && \
    rm -f PRSice_linux.zip && \
    chmod +x PRSice_linux && \
    chmod +x PRSice.R && \
    ln -sf /opt/prsice/PRSice_linux /usr/local/bin/PRSice_linux && \
    ln -sf /opt/prsice/PRSice.R /usr/local/bin/PRSice.R

# Install PRS-CS for Bayesian continuous shrinkage PRS (Job 10)
# Note: Python dependencies (scipy, h5py) already installed via requirements.txt
ARG PRSCS_VERSION=master
RUN set -eu; \
    git clone https://github.com/getian107/PRScs.git /opt/prscs && \
    cd /opt/prscs && \
    git checkout ${PRSCS_VERSION} && \
    chmod +x PRScs.py && \
    # Test that PRS-CS can be imported
    /opt/dxpy/bin/python3 -c "import sys; sys.path.insert(0, '/opt/prscs'); import PRScs" && \
    echo "PRS-CS installed successfully to /opt/prscs"

# Copy PRS-CS 1000 Genomes LD reference panel (European population)
# Files are pre-downloaded and extracted locally via scripts/download-docker-assets.sh
# Size: approximately 11GB uncompressed
# NOTE: Run ./scripts/download-docker-assets.sh before building this image
RUN mkdir -p /opt/prscs/ref
COPY docker-assets/prscs-ld-ref/ldblk_1kg_eur /opt/prscs/ref/ldblk_1kg_eur
RUN chmod -R a+rX /opt/prscs/ref && \
    ls -lh /opt/prscs/ref/ldblk_1kg_eur/ | head -10 && \
    echo "PRS-CS LD reference panel installed successfully to /opt/prscs/ref/ldblk_1kg_eur"

# Stage 8: Final image with smoke tests
FROM genomics-tools AS final

# Set working directory
WORKDIR /work

# Copy renv.lock for package version tracking
COPY renv.lock /opt/renv.lock

# Create directory for smoke test results
RUN mkdir -p /opt/smoke-tests

# Create smoke test script
RUN cat > /opt/smoke-tests/test-packages.R << 'EOF'
#!/usr/bin/env Rscript

# Smoke test: Verify critical packages load and basic functionality works
cat("===============================================\n")
cat("Package Smoke Tests\n")
cat("===============================================\n\n")

test_package <- function(pkg, test_expr = NULL) {
  cat(sprintf("Testing %s...", pkg))
  tryCatch({
    library(pkg, character.only = TRUE)
    version <- as.character(packageVersion(pkg))

    # Run optional test expression
    if (!is.null(test_expr)) {
      eval(parse(text = test_expr))
    }

    cat(sprintf(" OK (v%s)\n", version))
    return(TRUE)
  }, error = function(e) {
    cat(sprintf(" FAILED: %s\n", e$message))
    return(FALSE)
  })
}

# Test critical packages
tests <- list(
  list(pkg = "bigsnpr", test = "stopifnot(exists('snp_readBed'))"),
  list(pkg = "bigstatsr", test = "stopifnot(exists('big_SVD'))"),
  list(pkg = "data.table", test = "dt <- data.table(x=1:10); stopifnot(nrow(dt) == 10)"),
  list(pkg = "dplyr", test = "stopifnot(exists('mutate'))"),
  list(pkg = "ggplot2", test = "stopifnot(exists('ggplot'))"),
  list(pkg = "survival", test = "stopifnot(exists('coxph'))"),
  list(pkg = "foreach", test = "stopifnot(exists('foreach'))"),
  list(pkg = "doParallel", test = NULL),
  list(pkg = "optparse", test = NULL),
  list(pkg = "yaml", test = NULL),
  list(pkg = "jsonlite", test = NULL)
)

results <- sapply(tests, function(t) test_package(t$pkg, t$test))

cat("\n===============================================\n")
cat(sprintf("Results: %d/%d tests passed\n", sum(results), length(results)))
cat("===============================================\n")

if (!all(results)) {
  quit(status = 1)
}
EOF

RUN chmod +x /opt/smoke-tests/test-packages.R

# Create external tool smoke test
RUN cat > /opt/smoke-tests/test-tools.sh << 'EOF'
#!/bin/bash

echo "==============================================="
echo "External Tools Smoke Tests"
echo "==============================================="
echo ""

test_tool() {
  local tool=$1
  local test_cmd=$2

  echo -n "Testing ${tool}..."
  if command -v ${tool} &> /dev/null; then
    if eval "${test_cmd}" &> /dev/null; then
      echo " OK"
      return 0
    else
      echo " FOUND but test failed"
      return 1
    fi
  else
    echo " NOT FOUND"
    return 1
  fi
}

# Test critical tools
test_tool "dx" "dx --version"
test_tool "plink2" "plink2 --version"
test_tool "PRSice" "/opt/prsice/PRSice_linux --help"
test_tool "PRS-CS" "/opt/dxpy/bin/python3 /opt/prscs/PRScs.py --help"
test_tool "liftOver" "liftOver 2>&1 | grep -q 'liftOver'"
test_tool "quarto" "quarto --version"
test_tool "R" "R --version"
test_tool "Rscript" "Rscript --version"
test_tool "python3" "python3 --version"

echo ""
echo "Python Package Smoke Tests"
echo "-----------------------------------------------"
python3 <<'PY'
import importlib
from importlib.metadata import PackageNotFoundError, version
import sys

packages = [
    ("dxpy", "dxpy"),
    ("pandas", "pandas"),
    ("numpy", "numpy"),
    ("duckdb", "duckdb"),
    ("psutil", "psutil"),
    ("yaml", "PyYAML"),
    ("dateutil", "python-dateutil"),
    ("pytz", "pytz"),
    ("crc32c", "crc32c"),
    ("urllib3", "urllib3")
]

failed = False
for module_name, dist_name in packages:
    print(f"Testing {module_name}...", end="")
    try:
        module = importlib.import_module(module_name)
        try:
            pkg_version = version(dist_name)
        except PackageNotFoundError:
            pkg_version = getattr(module, "__version__", "unknown")
        print(f" OK ({pkg_version})")
    except Exception as exc:  # pragma: no cover - smoke test output only
        print(f" FAILED ({exc})")
        failed = True

if failed:
    sys.exit(1)
PY

if [ $? -ne 0 ]; then
  echo "Python package checks FAILED"
  exit 1
fi

echo ""
echo "==============================================="
echo "System Information"
echo "==============================================="
echo "CPU cores: $(nproc)"
echo "Memory: $(free -h | grep Mem | awk '{print $2}')"
echo "R version: $(R --version | head -1)"
echo "Python version: $(python3 --version)"
echo "==============================================="
EOF

RUN chmod +x /opt/smoke-tests/test-tools.sh

# Generate package manifest for SBOM
RUN R -e "installed <- as.data.frame(installed.packages()[, c('Package', 'Version', 'Built')]); \
  write.csv(installed, '/opt/package-manifest.csv', row.names = FALSE); \
  cat('Generated package manifest with', nrow(installed), 'packages\n')"

# Run smoke tests during build to verify everything works
RUN /opt/smoke-tests/test-packages.R
RUN /opt/smoke-tests/test-tools.sh

# Set environment variables for parallel processing
# These can be overridden at runtime
ENV OMP_NUM_THREADS=1
ENV MKL_NUM_THREADS=1
ENV OPENBLAS_NUM_THREADS=1
ENV R_DATATABLE_NUM_THREADS=0

# Create helper script to configure parallelism based on available cores
RUN cat > /usr/local/bin/configure-parallel.sh << 'EOF'
#!/bin/bash
# Configure parallel processing based on available cores

NCORES=$(nproc)
echo "Detected ${NCORES} CPU cores"

# For data.table (0 = use all cores)
export R_DATATABLE_NUM_THREADS=${NCORES}

# For OpenMP (used by many R packages)
export OMP_NUM_THREADS=${NCORES}

# Update R Makeconf for parallel compilation
if [ -w /usr/local/lib/R/etc/Makeconf ]; then
  sed -i "s/MAKEFLAGS = .*/MAKEFLAGS = -j${NCORES}/" /usr/local/lib/R/etc/Makeconf
fi

echo "Configured for ${NCORES}-core parallel processing"
EOF

RUN chmod +x /usr/local/bin/configure-parallel.sh

# Create entrypoint script
RUN cat > /usr/local/bin/docker-entrypoint.sh << 'EOF'
#!/bin/bash
set -e

# Configure parallel processing on startup
source /usr/local/bin/configure-parallel.sh

# Execute command
exec "$@"
EOF

RUN chmod +x /usr/local/bin/docker-entrypoint.sh

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["/bin/bash"]

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD R -e "library(bigsnpr)" || exit 1
