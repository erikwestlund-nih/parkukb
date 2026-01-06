#!/usr/bin/env bash
# Run a test Job 02 phenotype extraction.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
DATASET_ID="${JOB02_DATASET_ID:-${DX_DATASET_ID:-}}"
DESTINATION="${JOB02_PROD_DEST:-${DX_DEST_PROD:-/outputs/phenotypes/}}"
TEST_DESTINATION="${JOB02_TEST_DEST:-${DX_DEST_TEST:-/test_outputs/}}"
OUTPUT_PREFIX="${JOB02_OUTPUT_PREFIX:-pd_phenotypes}"
JOB_NAME="manual_phenotype_extraction"
TEST_MODE=false
DESTINATION_SET=false

usage() {
  cat <<'USAGE'
Usage: ./run_single_job.sh [options]

Submit a Job 02 phenotype extraction (writes to /outputs/phenotypes/ by default).

Options:
  --dataset <dx-record>      UK Biobank dataset ID (e.g., project-xxx:record-yyy).
  --destination <path>       DNAnexus folder for outputs (default: /outputs/phenotypes/).
  --output-prefix <prefix>   Prefix for output files (default: pd_phenotypes).
  --dry-run                  Print commands without executing them.
  --test                     Use test destination/name (overrides destination unless explicitly set).
  --yes                      Skip confirmation prompts.
  --help                     Show this message.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dataset)
      DATASET_ID="$2"
      shift 2
      ;;
    --destination)
      DESTINATION="$2"
      DESTINATION_SET=true
      shift 2
      ;;
    --output-prefix)
      OUTPUT_PREFIX="$2"
      shift 2
      ;;
    --test)
      TEST_MODE=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --yes)
      AUTO_CONFIRM=true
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

if [[ -z "$DATASET_ID" ]]; then
  read -r -p "Enter UK Biobank dataset ID (project-xxx:record-yyy): " DATASET_ID
fi

if [[ -z "$DATASET_ID" ]]; then
  echo "Dataset ID is required."
  exit 1
fi

if [[ "$TEST_MODE" == "true" && "$DESTINATION_SET" == "false" ]]; then
  DESTINATION="$TEST_DESTINATION"
fi

if [[ "$TEST_MODE" == "true" ]]; then
  JOB_NAME="test_phenotype_extraction"
else
  JOB_NAME="manual_phenotype_extraction"
fi

print_header "Job 02: Phenotype Extraction"
print_field "Dataset" "${DATASET_ID}"
print_field "Destination" "${DESTINATION}"
print_field "Output prefix" "${OUTPUT_PREFIX}"
print_field "Test mode" "${TEST_MODE}"
print_field "Dry run" "${DRY_RUN}"
echo ""

require_virtualenv
require_dx_cli
if [[ "$DRY_RUN" != "true" ]]; then
  require_dx_login
  echo "Logged in as: $(dx whoami)"
  echo ""
fi

if [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Submit test extraction? (yes/no): " confirm
  if [[ "$confirm" != "yes" ]]; then
    echo "Cancelled."
    exit 0
  fi
  echo ""
fi

CMD=(dx run /jobs/parkukb_v2_extract_phenotypes
     -idataset_id="${DATASET_ID}"
     -ioutput_prefix="${OUTPUT_PREFIX}"
     --destination="${DESTINATION}"
     --name="test_phenotype_extraction"
     --brief
     --yes)

run_command "${CMD[@]}"

echo ""
echo "Submission queued (Job 02)."
echo "Monitor with:"
echo "  dx find jobs --name '${JOB_NAME}' --created-after=-1h"
echo "Check outputs:"
echo "  dx ls ${DESTINATION}"
