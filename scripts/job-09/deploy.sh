#!/bin/bash
# Deploy Job 09: Lassosum scoring applet

set -e

OVERWRITE_FLAG=""
AUTO_CONFIRM=false
IMAGE_VERSION=""
DRY_RUN=false

usage() {
  cat <<'USAGE'
Usage: ./deploy.sh [options]

Deploy Job 09 Lassosum applet to DNAnexus.

Options:
  --image-version <version>  Update dxapp.json version field before building
  --overwrite, -f            Overwrite existing applet if present
  --yes                      Skip confirmation prompts
  --dry-run                  Show commands without executing
  --help                     Show this message

Example:
  ./scripts/job-09/deploy.sh --image-version 2.3 --yes --overwrite
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --image-version)
      IMAGE_VERSION="$2"
      shift 2
      ;;
    --overwrite|-f)
      OVERWRITE_FLAG="--overwrite"
      shift
      ;;
    --yes)
      AUTO_CONFIRM=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option: $1"
      echo ""
      usage
      exit 1
      ;;
  esac
done

echo "================================================================"
echo "Deploying Job 09: Lassosum Scoring"
echo "================================================================"
echo ""

if [[ "$DRY_RUN" != "true" ]]; then
  if ! command -v dx >/dev/null 2>&1; then
    echo "Error: dx CLI not found"
    exit 1
  fi

  if ! dx whoami >/dev/null 2>&1; then
    echo "Error: Not logged in to DNAnexus"
    echo "Run: dx login"
    exit 1
  fi
  echo "Logged in as: $(dx whoami)"
  echo ""
else
  echo "[dry-run mode]"
  echo ""
fi

if [[ -n "$IMAGE_VERSION" ]]; then
  echo "Updating dxapp.json version to: ${IMAGE_VERSION}"
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[dry-run] Would update jobs/09_rebuild_lassosum_job/dxapp.json"
  else
    python3 -c "
import json
with open('jobs/09_rebuild_lassosum_job/dxapp.json', 'r+') as f:
    data = json.load(f)
    data['version'] = '${IMAGE_VERSION}'
    f.seek(0)
    json.dump(data, f, indent=2)
    f.truncate()
    f.write('\n')
"
    echo "Version updated in dxapp.json"
  fi
  echo ""
fi

if [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with deployment? (yes/no): " confirm
  if [[ "$confirm" != "yes" ]]; then
    echo "Cancelled."
    exit 0
  fi
  echo ""
fi

echo "Building applet from jobs/09_rebuild_lassosum_job/..."
if [[ "$DRY_RUN" == "true" ]]; then
  echo "[dry-run] Would run: dx build ${OVERWRITE_FLAG} --destination /jobs/parkukb_v2_lassosum"
else
  cd jobs/09_rebuild_lassosum_job
  dx build ${OVERWRITE_FLAG} --destination /jobs/parkukb_v2_lassosum
  cd ../..
fi

echo ""
echo "================================================================"
echo "Deployment complete!"
echo "================================================================"
echo ""
echo "Applet location: /jobs/parkukb_v2_lassosum"
echo ""
echo "Next steps:"
echo "  1. Smoke test: ./scripts/job-09/run_single_job.sh --test --gene APOE --cell Ast --chromosome 19"
echo "  2. Stage test cohort: ./scripts/job-09/run_all_jobs.sh --chromosome 19 --test"
echo "  3. Production sweep: ./scripts/job-09/run_all_jobs.sh --chromosome all"
echo ""
