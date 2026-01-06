#!/bin/bash
# Run script for UKBB Parkinson's Analysis Docker container
# Provides convenient interface to start container with proper settings

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Change to docker directory
cd "$(dirname "$0")"

# Load environment variables if .env exists
if [ -f .env ]; then
    export $(grep -v '^#' .env | xargs)
fi

VERSION=${VERSION:-1.0.0}
REGISTRY=${REGISTRY:-ghcr.io/erikwestlund}
IMAGE_NAME=${IMAGE_NAME:-parkukb-analysis}
FULL_IMAGE="${REGISTRY}/${IMAGE_NAME}:${VERSION}"

# Detect available cores and memory
AVAILABLE_CPUS=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo "8")
AVAILABLE_MEM_KB=$(grep MemTotal /proc/meminfo 2>/dev/null | awk '{print $2}' || echo "16777216")
AVAILABLE_MEM_GB=$((AVAILABLE_MEM_KB / 1024 / 1024))

# Use environment settings or detected values
USE_CPUS=${MAX_CPUS:-$AVAILABLE_CPUS}
USE_MEM=${MAX_MEMORY:-${AVAILABLE_MEM_GB}G}

echo "==============================================="
echo "UKBB Parkinson's Analysis Container"
echo "==============================================="
echo ""
echo "Image: ${FULL_IMAGE}"
echo "CPUs: ${USE_CPUS} (${AVAILABLE_CPUS} available)"
echo "Memory: ${USE_MEM} (~${AVAILABLE_MEM_GB}G available)"
echo ""

# Parse command line arguments
MODE="interactive"
COMMAND=""
DETACHED=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --compose)
            MODE="compose"
            shift
            ;;
        --detach|-d)
            DETACHED=true
            shift
            ;;
        --exec)
            MODE="exec"
            COMMAND="$2"
            shift 2
            ;;
        --test)
            MODE="test"
            shift
            ;;
        --shell)
            MODE="shell"
            shift
            ;;
        --help|-h)
            cat << EOF
Usage: $0 [OPTIONS]

Options:
  --compose         Use Docker Compose (recommended)
  --detach, -d      Run in detached mode
  --exec CMD        Execute specific command
  --test            Run smoke tests
  --shell           Interactive shell (default)
  --help, -h        Show this help message

Examples:
  $0                          # Interactive shell
  $0 --compose                # Start with Docker Compose
  $0 --exec "R --version"     # Run specific command
  $0 --test                   # Run smoke tests
  $0 --compose --detach       # Start in background

Environment:
  Configure settings in .env file (see .env.example)
EOF
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# Check if image exists
if ! docker image inspect "${FULL_IMAGE}" > /dev/null 2>&1; then
    echo -e "${YELLOW}Image not found: ${FULL_IMAGE}${NC}"
    echo "Building image first..."
    ./build.sh
fi

# Run based on mode
case $MODE in
    compose)
        echo "Starting container with Docker Compose..."
        if [ "$DETACHED" = true ]; then
            docker compose up -d analysis
            echo -e "${GREEN}✓ Container started in background${NC}"
            echo ""
            echo "To attach: docker attach parkukb-analysis"
            echo "To stop: docker compose down"
        else
            docker compose up analysis
        fi
        ;;

    test)
        echo "Running smoke tests..."
        echo ""
        REGISTRY="${REGISTRY}" IMAGE_NAME="${IMAGE_NAME}" VERSION="${VERSION}" \
            docker compose --profile test run --rm test
        ;;

    exec)
        echo "Executing: ${COMMAND}"
        echo ""
        docker run --rm \
            --platform linux/amd64 \
            --cpus="${USE_CPUS}" \
            --memory="${USE_MEM}" \
            -v "$(pwd)/..":/work \
            -v "$(pwd)/../data":/data \
            -v "$(pwd)/../results":/results \
            -w /work \
            "${FULL_IMAGE}" \
            bash -c "${COMMAND}"
        ;;

    shell|interactive)
        echo "Starting interactive shell..."
        echo -e "${BLUE}Type 'exit' to quit${NC}"
        echo ""

        DOCKER_OPTS="-it --rm"
        if [ "$DETACHED" = true ]; then
            DOCKER_OPTS="-d"
        fi

        docker run ${DOCKER_OPTS} \
            --name parkukb-analysis-$(date +%s) \
            --platform linux/amd64 \
            --cpus="${USE_CPUS}" \
            --memory="${USE_MEM}" \
            --shm-size="${SHM_SIZE:-8g}" \
            -e "R_DATATABLE_NUM_THREADS=${USE_CPUS}" \
            -e "OMP_NUM_THREADS=${USE_CPUS}" \
            -e "MKL_NUM_THREADS=${USE_CPUS}" \
            -e "OPENBLAS_NUM_THREADS=${USE_CPUS}" \
            -v "$(pwd)/..":/work \
            -v "$(pwd)/../data":/data \
            -v "$(pwd)/../results":/results \
            -v "$(pwd)/../data/cached":/cache \
            -v "$(pwd)/../data/scratch":/scratch \
            -w /work \
            "${FULL_IMAGE}" \
            /bin/bash

        if [ "$DETACHED" = true ]; then
            echo -e "${GREEN}✓ Container started in background${NC}"
        fi
        ;;
esac

echo ""
