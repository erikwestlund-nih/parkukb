#!/bin/bash
# Deploy Job 06: Harmonize eQTL Summary Statistics

set -e

echo "================================================================"
echo "Deploying Job 06: eQTL Harmonization"
echo "================================================================"
echo ""

# Check dx CLI
if ! command -v dx &> /dev/null; then
    echo "Error: dx CLI not found"
    exit 1
fi

# Check login
if ! dx whoami &> /dev/null; then
    echo "Error: Not logged in to DNAnexus"
    echo "Run: dx login"
    exit 1
fi

# Build and deploy applet
echo "Building applet from jobs/06_eqtl_harmonization/..."
cd jobs/06_eqtl_harmonization

OVERWRITE_FLAG=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --overwrite|-f)
            OVERWRITE_FLAG="--overwrite"
            shift
            ;;
        *)
            shift
            ;;
    esac
done

dx build ${OVERWRITE_FLAG} --destination /jobs/parkukb_v2_harmonize_eqtl

cd ../..

echo ""
echo "================================================================"
echo "Deployment complete!"
echo "================================================================"
echo ""
echo "Applet location: /jobs/parkukb_v2_harmonize_eqtl"
echo ""
echo "Next steps:"
echo "  1. Test single combination: ./scripts/job-06/run_single_job.sh"
echo "  2. Test chromosome 19: ./scripts/job-06/run_all_jobs.sh --chromosome 19 --test"
echo "  3. Run production: ./scripts/job-06/run_all_jobs.sh --chromosome all"
echo ""
