#!/usr/bin/env bash
# Helper script for dev server builds at ~/code/parkukb
# Builds the analysis container and pushes it to GHCR (JHBiostatCenter)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
JOB_DIR="${PROJECT_ROOT}/jobs/01_create_analysis_container"

if [ ! -d "${JOB_DIR}" ]; then
  echo "Job directory not found: ${JOB_DIR}" >&2
  exit 1
fi

if [ ! -x "${JOB_DIR}/build.sh" ]; then
  echo "Build script missing or not executable: ${JOB_DIR}/build.sh" >&2
  exit 1
fi

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is required but not found in PATH" >&2
  exit 1
fi

if ! docker info >/dev/null 2>&1; then
  echo "Docker daemon is not running" >&2
  exit 1
fi

# Load credentials/overrides from project .env if present
if [ -f "${PROJECT_ROOT}/.env" ]; then
  set -a
  # shellcheck source=/dev/null
  source "${PROJECT_ROOT}/.env"
  set +a
fi

REGISTRY_DEFAULT="ghcr.io/jhbiostatcenter"
IMAGE_NAME_DEFAULT="parkukb-analysis"

REGISTRY=${REGISTRY:-${GHCR_REGISTRY:-$REGISTRY_DEFAULT}}
IMAGE_NAME=${IMAGE_NAME:-${GHCR_IMAGE_NAME:-$IMAGE_NAME_DEFAULT}}

VERSION=""
TAG_LATEST=false
NO_CACHE=false
SKIP_TESTS=false
PUSH=true
ASSUME_YES=${BUILD_ASSUME_YES:-false}

usage() {
  cat <<'EOF'
Usage: build-container-dev.sh [OPTIONS]

Options:
  --version X.Y.Z     Image version tag (default: <date>-dev)
  --tag-latest        Also tag/push ghcr.io/...:latest
  --no-cache          Build without Docker cache
  --skip-tests        Skip smoke tests (faster, riskier)
  --no-push           Build locally only (skip GHCR push)
  --yes               Skip confirmation prompt (or set BUILD_ASSUME_YES=true)
  --help              Show this message

Environment overrides (via .env or exported vars):
  REGISTRY            Target registry (default ghcr.io/jhbiostatcenter)
  IMAGE_NAME          Repository name (default parkukb-analysis)
  GHCR_USERNAME       GHCR username (required for push)
  GHCR_TOKEN          GHCR PAT with write:packages scope
EOF
}

while [[ $# -gt 0 ]]; do
  case $1 in
    --version)
      VERSION=$2
      shift 2
      ;;
    --tag-latest)
      TAG_LATEST=true
      shift
      ;;
    --no-cache)
      NO_CACHE=true
      shift
      ;;
    --skip-tests)
      SKIP_TESTS=true
      shift
      ;;
    --no-push)
      PUSH=false
      shift
      ;;
    --yes|--assume-yes)
      ASSUME_YES=true
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      exit 1
      ;;
  esac
done

if [ -z "$VERSION" ]; then
  VERSION="$(date -u +%Y.%m.%d)-dev"
  echo "No --version supplied; using ${VERSION}" >&2
fi

cat <<EOF
===============================================
Dev Build Configuration
===============================================
Project root : ${PROJECT_ROOT}
Registry     : ${REGISTRY}
Image name   : ${IMAGE_NAME}
Version tag  : ${VERSION}
Tag latest   : ${TAG_LATEST}
Use cache    : $([ "$NO_CACHE" = true ] && echo "No" || echo "Yes")
Run tests    : $([ "$SKIP_TESTS" = true ] && echo "No" || echo "Yes")
Push to GHCR : $([ "$PUSH" = true ] && echo "Yes" || echo "No")
===============================================
EOF

if [ "$ASSUME_YES" != true ]; then
  read -r -p "Continue? (y/N) " reply
  if [[ ! $reply =~ ^[Yy]$ ]]; then
    echo "Aborting build"
    exit 0
  fi
else
  echo "Auto-confirm enabled (--yes / BUILD_ASSUME_YES)"
fi

cd "$JOB_DIR"

BUILD_ARGS=("./build.sh" "--version" "${VERSION}")

if [ "$PUSH" = true ]; then
  BUILD_ARGS+=("--push")
fi

if [ "$NO_CACHE" = true ]; then
  BUILD_ARGS+=("--no-cache")
fi

if [ "$SKIP_TESTS" = true ]; then
  BUILD_ARGS+=("--skip-tests")
fi

if [ "$TAG_LATEST" = true ]; then
  BUILD_ARGS+=("--tag-latest")
fi

export REGISTRY IMAGE_NAME TAG_LATEST PLATFORM_OVERRIDE=linux/amd64

echo "Running: ${BUILD_ARGS[*]}"
echo ""

"${BUILD_ARGS[@]}"

echo ""
echo "Build script completed. Resulting image: ${REGISTRY}/${IMAGE_NAME}:${VERSION}"

if [ "$PUSH" != true ]; then
  cat <<EOF
Next steps:
  docker run -it --rm ${REGISTRY}/${IMAGE_NAME}:${VERSION}
  ./scripts/build-container-dev.sh --version ${VERSION} --tag-latest --yes   # to re-run with extra tagging/push later
EOF
fi
