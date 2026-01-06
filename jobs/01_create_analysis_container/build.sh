#!/bin/bash
# Build script for UKBB Parkinson's Analysis Docker container
# Creates versioned, reproducible container images

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "==============================================="
echo "UKBB Parkinson's Analysis Container Builder"
echo "==============================================="
echo ""

# Change to job directory
cd "$(dirname "$0")"

# Load environment variables from project root .env
PROJECT_ROOT="$(cd ../.. && pwd)"
if [ -f "${PROJECT_ROOT}/.env" ]; then
    echo "Loading configuration from ${PROJECT_ROOT}/.env"
    export $(grep -v '^#' "${PROJECT_ROOT}/.env" | grep -v '^$' | xargs)
else
    echo -e "${YELLOW}Warning: .env file not found in project root${NC}"
    echo "Create ${PROJECT_ROOT}/.env with GHCR_USERNAME and GHCR_TOKEN"
    echo ""
fi

# Set defaults if not in environment
VERSION=${VERSION:-1.0.0}
REGISTRY=${REGISTRY:-ghcr.io/erikwestlund}
IMAGE_NAME=${IMAGE_NAME:-parkukb-analysis}
# Whether to tag/push the image as :latest in addition to the version tag
TAG_LATEST_DEFAULT=${TAG_LATEST:-false}

# Generate build metadata
BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ')
VCS_REF=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")

# Detect host architecture and derive default build platform
ARCH=$(uname -m)
case "$ARCH" in
    x86_64)
        HOST_PLATFORM="linux/amd64"
        ;;
    aarch64|arm64)
        HOST_PLATFORM="linux/arm64"
        ;;
    *)
        HOST_PLATFORM="linux/amd64"
        echo -e "${YELLOW}Warning: Unknown architecture $ARCH, assuming host platform linux/amd64${NC}"
        ;;
esac

# Default to explicit linux/amd64 builds unless overridden
PLATFORM_OVERRIDE=${PLATFORM_OVERRIDE:-${TARGET_PLATFORM:-}}  # env override
DEFAULT_PLATFORM="linux/amd64"
PLATFORM=${PLATFORM_OVERRIDE:-$DEFAULT_PLATFORM}

if [ "$PLATFORM" != "$HOST_PLATFORM" ]; then
    echo -e "${YELLOW}Info: Cross-building for ${PLATFORM} from host ${HOST_PLATFORM}${NC}"
fi

# Full image name
FULL_IMAGE="${REGISTRY}/${IMAGE_NAME}"

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo -e "${RED}Error: Docker is not running${NC}"
    exit 1
fi

# Enable BuildKit for better performance
export DOCKER_BUILDKIT=1

# Parse command line arguments
NO_CACHE=false
PUSH_IMAGE=false
RUN_TESTS=true
TAG_LATEST=${TAG_LATEST_DEFAULT}

while [[ $# -gt 0 ]]; do
    case $1 in
        --no-cache)
            NO_CACHE=true
            shift
            ;;
        --push)
            PUSH_IMAGE=true
            shift
            ;;
        --skip-tests)
            RUN_TESTS=false
            shift
            ;;
        --tag-latest)
            TAG_LATEST=true
            shift
            ;;
        --platform)
            PLATFORM=$2
            shift 2
            ;;
        --version)
            VERSION=$2
            shift 2
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            echo "Usage: $0 [--no-cache] [--push] [--skip-tests] [--tag-latest] [--platform linux/amd64] [--version X.Y.Z]"
            exit 1
            ;;
    esac
done

# Final build configuration after parsing arguments
echo "Build Configuration:"
echo "  Image: ${FULL_IMAGE}"
echo "  Version: ${VERSION}"
echo "  Platform: ${PLATFORM}"
echo "  Build Date: ${BUILD_DATE}"
echo "  Git Commit: ${VCS_REF}"
echo "  Max CPUs: ${MAX_CPUS:-32}"
echo "  Max Memory: ${MAX_MEMORY:-64G}"
echo "  Tag latest alias: ${TAG_LATEST}"
echo "  Use cache: $([ "${NO_CACHE}" = true ] && echo "No" || echo "Yes")"
echo ""

# Ensure artifacts directory exists
mkdir -p test-results

# Build the image (run from project root to simplify Docker context paths)
DOCKERFILE_REL="jobs/01_create_analysis_container/Dockerfile"

echo "Step 1: Building Docker image..."
echo "  This may take 15-30 minutes on first build"
echo ""

pushd "${PROJECT_ROOT}" > /dev/null

BUILD_CMD=(
    docker build
    --platform "${PLATFORM}"
    --build-arg "R_VERSION=4.4.1"
    --build-arg "BUILD_DATE=${BUILD_DATE}"
    --build-arg "VCS_REF=${VCS_REF}"
    --build-arg "VERSION=${VERSION}"
    --file "${DOCKERFILE_REL}"
    --progress=plain
)

if [ "${NO_CACHE}" = true ]; then
    BUILD_CMD+=(--no-cache)
fi

BUILD_CMD+=(--tag "${FULL_IMAGE}:${VERSION}")

if [ "${TAG_LATEST}" = true ]; then
    BUILD_CMD+=(--tag "${FULL_IMAGE}:latest")
fi

BUILD_CMD+=(".")

"${BUILD_CMD[@]}"
BUILD_RESULT=$?

popd > /dev/null

if [ ${BUILD_RESULT} -ne 0 ]; then
    echo -e "${RED}Error: Docker build failed${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Docker image built successfully${NC}"
echo ""

# Get image size
IMAGE_SIZE=$(docker images "${FULL_IMAGE}:${VERSION}" --format "{{.Size}}")
echo "Image size: ${IMAGE_SIZE}"
echo ""

# Run smoke tests
if [ "$RUN_TESTS" = true ]; then
    echo "Step 2: Running smoke tests..."
    echo ""

    # Create test results directory
    mkdir -p test-results

    if ! REGISTRY="${REGISTRY}" IMAGE_NAME="${IMAGE_NAME}" VERSION="${VERSION}" \
        docker compose --profile test run --rm test \
        > test-results/smoke-test.log 2>&1; then
        echo -e "${RED}✗ Smoke tests failed${NC}"
        echo "Check test-results/smoke-test.log for details"
        exit 1
    fi

    echo -e "${GREEN}✓ Smoke tests passed${NC}"
    echo ""
fi

# Extract and save package manifest (SBOM)
echo "Step 3: Extracting package manifest..."
docker run --rm "${FULL_IMAGE}:${VERSION}" cat /opt/package-manifest.csv > test-results/package-manifest.csv

if [ -f test-results/package-manifest.csv ]; then
    PACKAGE_COUNT=$(wc -l < test-results/package-manifest.csv)
    echo -e "${GREEN}✓ Extracted manifest with $((PACKAGE_COUNT - 1)) packages${NC}"
    echo "  Saved to: test-results/package-manifest.csv"
else
    echo -e "${YELLOW}Warning: Could not extract package manifest${NC}"
fi
echo ""

# Generate image metadata file
echo "Step 4: Generating image metadata..."
TAGS_JSON="\"${FULL_IMAGE}:${VERSION}\""
if [ "${TAG_LATEST}" = true ]; then
  TAGS_JSON="${TAGS_JSON},\n    \"${FULL_IMAGE}:latest\""
fi

cat > test-results/image-metadata.json << EOF
{
  "image": "${FULL_IMAGE}",
  "version": "${VERSION}",
  "platform": "${PLATFORM}",
  "build_date": "${BUILD_DATE}",
  "vcs_ref": "${VCS_REF}",
  "size": "${IMAGE_SIZE}",
  "r_version": "4.4.1",
  "tags": [
    ${TAGS_JSON}
  ]
}
EOF

echo -e "${GREEN}✓ Metadata saved to test-results/image-metadata.json${NC}"
echo ""

# Calculate image digest
echo "Step 5: Computing image digest..."
IMAGE_DIGEST=$(docker inspect "${FULL_IMAGE}:${VERSION}" --format='{{.Id}}')
echo "Image ID: ${IMAGE_DIGEST}"
echo "${IMAGE_DIGEST}" > test-results/image-digest.txt
echo ""

# Push to registry if requested
if [ "$PUSH_IMAGE" = true ]; then
    echo "Step 6: Pushing image to registry..."
    echo ""

    # Check if logged in to registry
    if [[ ${REGISTRY} == ghcr.io* ]]; then
        echo "Pushing to GitHub Container Registry"

        # Attempt to login with credentials from .env
        if [ -n "$GHCR_USERNAME" ] && [ -n "$GHCR_TOKEN" ]; then
            echo "Logging in with credentials from .env..."
            echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USERNAME" --password-stdin

            if [ $? -ne 0 ]; then
                echo -e "${RED}✗ Failed to login to GHCR${NC}"
                echo "Check your GHCR_USERNAME and GHCR_TOKEN in .env"
                exit 1
            fi
            echo -e "${GREEN}✓ Logged in to GHCR${NC}"
        else
            echo -e "${YELLOW}Warning: GHCR_USERNAME or GHCR_TOKEN not set in .env${NC}"
            echo "Attempting push with existing credentials..."
        fi
    fi

    docker push "${FULL_IMAGE}:${VERSION}"
    PUSH_VERSION_STATUS=$?

    if [ $PUSH_VERSION_STATUS -ne 0 ]; then
        echo -e "${RED}✗ Failed to push image${NC}"
        exit 1
    fi

    if [ "${TAG_LATEST}" = true ]; then
        docker push "${FULL_IMAGE}:latest"
        PUSH_LATEST_STATUS=$?

        if [ $PUSH_LATEST_STATUS -ne 0 ]; then
            echo -e "${RED}✗ Failed to push latest tag${NC}"
            exit 1
        fi
    fi

    echo -e "${GREEN}✓ Image pushed successfully${NC}"
    echo ""
    echo "Image URLs:"
    echo "  ${FULL_IMAGE}:${VERSION}"
    if [ "${TAG_LATEST}" = true ]; then
        echo "  ${FULL_IMAGE}:latest"
    fi
fi

# Summary
echo ""
echo "==============================================="
echo "Build Complete!"
echo "==============================================="
echo ""
echo "Image: ${FULL_IMAGE}:${VERSION}"
echo "Size: ${IMAGE_SIZE}"
echo "Digest: ${IMAGE_DIGEST:0:19}..."
echo ""
echo "Next steps:"
echo ""
echo "1. Test the image locally:"
echo "   docker run -it --rm ${FULL_IMAGE}:${VERSION}"
echo ""
echo "2. Run with Docker Compose:"
echo "   docker compose up -d analysis"
echo ""
echo "3. Push to registry:"
echo "   ./build.sh --push --version ${VERSION}"
if [ "${TAG_LATEST}" = false ]; then
  echo "   # add --tag-latest if you also need to publish the latest alias"
fi
echo ""
echo "4. Create DNAnexus asset:"
echo "   dx-docker create-asset ${FULL_IMAGE}:${VERSION}"
echo ""
echo "Artifacts saved to: test-results/"
echo "  - package-manifest.csv (SBOM)"
echo "  - image-metadata.json"
echo "  - image-digest.txt"
echo "  - smoke-test.log"
echo ""
