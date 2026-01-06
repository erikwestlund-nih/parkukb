#!/bin/bash
# Deploy Job 07: PRSice2 scoring applet

set -e

echo "================================================================"
echo "Deploying Job 07: PRSice2 Scoring"
echo "================================================================"
echo ""

if ! command -v dx >/dev/null 2>&1; then
  echo "Error: dx CLI not found"
  exit 1
fi

if ! dx whoami >/dev/null 2>&1; then
  echo "Error: Not logged in to DNAnexus"
  echo "Run: dx login"
  exit 1
fi

echo "Building applet from jobs/07_rebuild_prsice2_job/..."
cd jobs/07_rebuild_prsice2_job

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

dx build ${OVERWRITE_FLAG} --destination /jobs/parkukb_v2_prsice2
cd ../..

echo ""
echo "================================================================"
echo "Deployment complete!"
echo "================================================================"
echo ""
echo "Applet location: /jobs/parkukb_v2_prsice2"
echo ""
echo "Next steps:"
echo "  1. Smoke test: ./scripts/job-07/run_single_job.sh"
echo "  2. Stage test cohort: ./scripts/job-07/run_all_jobs.sh --chromosome 19 --test"
echo "  3. Production sweep: ./scripts/job-07/run_all_jobs.sh --chromosome all"
echo ""
