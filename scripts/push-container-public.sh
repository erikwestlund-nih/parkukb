#!/usr/bin/env bash
# Push container to GHCR and make it public
# This script pushes a local container image to GitHub Container Registry
# and ensures it's publicly accessible

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Load credentials from .env
if [ ! -f "${PROJECT_ROOT}/.env" ]; then
    echo "Error: .env file not found at ${PROJECT_ROOT}/.env"
    echo "Create .env with:"
    echo "  GHCR_USERNAME=your_github_username"
    echo "  GHCR_TOKEN=your_github_token"
    exit 1
fi

set -a
# shellcheck source=/dev/null
source "${PROJECT_ROOT}/.env"
set +a

if [ -z "${GHCR_USERNAME:-}" ] || [ -z "${GHCR_TOKEN:-}" ]; then
    echo "Error: GHCR_USERNAME and GHCR_TOKEN must be set in .env"
    exit 1
fi

# Parse arguments
VERSION="${1:-}"
REGISTRY="ghcr.io/jhbiostatcenter"
IMAGE_NAME="parkukb-analysis"

if [ -z "$VERSION" ]; then
    echo "Usage: $0 <version>"
    echo ""
    echo "Example: $0 2.0"
    exit 1
fi

FULL_IMAGE="${REGISTRY}/${IMAGE_NAME}:${VERSION}"

echo "========================================="
echo "Push Container to GHCR (Public)"
echo "========================================="
echo ""
echo "Image: ${FULL_IMAGE}"
echo "User:  ${GHCR_USERNAME}"
echo ""

# Login to GHCR
echo "Logging in to GHCR..."
echo "${GHCR_TOKEN}" | docker login ghcr.io -u "${GHCR_USERNAME}" --password-stdin

if [ $? -ne 0 ]; then
    echo "Error: Failed to login to GHCR"
    exit 1
fi

echo ""
echo "Login successful!"
echo ""

# Check if image exists locally
if ! docker image inspect "${FULL_IMAGE}" > /dev/null 2>&1; then
    echo "Error: Image ${FULL_IMAGE} not found locally"
    echo "Build it first with:"
    echo "  ./scripts/build-container.sh --version ${VERSION}"
    exit 1
fi

# Push the image
echo "Pushing ${FULL_IMAGE}..."
docker push "${FULL_IMAGE}"

if [ $? -ne 0 ]; then
    echo "Error: Failed to push image"
    exit 1
fi

echo ""
echo "Push successful!"
echo ""
echo "========================================="
echo "Making Image Public"
echo "========================================="
echo ""
echo "To make this image public, you need to:"
echo ""
echo "1. Check organization settings allow public packages:"
echo "   https://github.com/organizations/jhbiostatcenter/settings/packages"
echo ""
echo "2. Go to package settings:"
echo "   https://github.com/orgs/jhbiostatcenter/packages/container/${IMAGE_NAME}/settings"
echo ""
echo "3. Under 'Danger Zone', change visibility to 'Public'"
echo ""
echo "Note: Organization admins may need to enable public packages first"
echo ""
echo "========================================="
echo ""
echo "Image pushed: ${FULL_IMAGE}"
echo ""
echo "After making it public, test with:"
echo "  docker pull ${FULL_IMAGE}"
echo ""
