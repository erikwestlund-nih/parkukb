#!/bin/bash
# Upload parkukb-analysis container to DNAnexus as an asset
# Run this on a Linux machine with Docker and dx-toolkit installed

set -e

CONTAINER_VERSION="${1:-2.4}"
CONTAINER_IMAGE="ghcr.io/jhbiostatcenter/parkukb-analysis:${CONTAINER_VERSION}"
OUTPUT_PATH="${2:-/docker_assets/}"

echo "================================================================"
echo "Upload Container to DNAnexus Asset"
echo "================================================================"
echo "Container: ${CONTAINER_IMAGE}"
echo "Output path: ${OUTPUT_PATH}"
echo ""

# Check prerequisites
if ! command -v docker &> /dev/null; then
    echo "ERROR: docker not found. Please install Docker."
    exit 1
fi

if ! command -v dx &> /dev/null; then
    echo "ERROR: dx not found. Please install dx-toolkit."
    exit 1
fi

if ! command -v dx-docker &> /dev/null; then
    echo "ERROR: dx-docker not found. Please install dx-toolkit."
    exit 1
fi

# Check if logged in to DNAnexus
if ! dx whoami &> /dev/null; then
    echo "ERROR: Not logged in to DNAnexus. Run 'dx login' first."
    exit 1
fi

echo "Pulling container from GHCR..."
docker pull "${CONTAINER_IMAGE}"

echo ""
echo "Creating output folder on DNAnexus..."
dx mkdir -p "${OUTPUT_PATH}" 2>/dev/null || true

echo ""
echo "Creating DNAnexus asset (this may take 10-20 minutes)..."
dx-docker create-asset \
    --alternative_export \
    --output_path "${OUTPUT_PATH}" \
    "${CONTAINER_IMAGE}"

echo ""
echo "================================================================"
echo "Asset created successfully!"
echo "================================================================"
echo ""
echo "The asset record ID will be printed above."
echo "Copy the record ID (record-XXXX) and update it in:"
echo "  - jobs/08_rebuild_ldpred2_job/dxapp.json"
echo "  - jobs/09_rebuild_lassosum_job/dxapp.json"
echo "  - jobs/10_rebuild_prscs_job/dxapp.json"
echo ""
echo "Add this to each dxapp.json:"
echo ""
echo '  "assetDepends": ['
echo '    {'
echo '      "id": "record-XXXX"  # Replace with your asset ID'
echo '    }'
echo '  ],'
