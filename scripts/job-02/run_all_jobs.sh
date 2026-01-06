#!/usr/bin/env bash
# Run the full Job 02 phenotype extraction (production).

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
JOB_NAME="${JOB02_JOB_NAME:-prod_phenotype_extraction_v2}"
TEST_MODE=false
DESTINATION_SET=false

usage() {
  cat <<'USAGE'
Usage: ./run_all_jobs.sh [options]

Submit the full production Job 02 phenotype extraction.

Options:
  --dataset <dx-record>      UK Biobank dataset ID (project-xxx:record-yyy).
  --destination <path>       DNAnexus folder for outputs (default: /outputs/phenotypes/).
  --output-prefix <prefix>   Prefix for output files (default: pd_phenotypes).
  --job-name <name>          Custom DNAnexus job name (default: prod_phenotype_extraction_v2).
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
    --job-name)
      JOB_NAME="$2"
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
fi

if [[ "$TEST_MODE" == "true" ]]; then
  print_header "Job 02: Test Phenotype Extraction"
else
  print_header "Job 02: Production Phenotype Extraction"
fi
print_field "Dataset" "${DATASET_ID}"
print_field "Destination" "${DESTINATION}"
print_field "Output prefix" "${OUTPUT_PREFIX}"
print_field "Test mode" "${TEST_MODE}"
print_field "Job name" "${JOB_NAME}"
print_field "Dry run" "${DRY_RUN}"
echo ""

require_virtualenv
require_dx_cli
if [[ "$DRY_RUN" != "true" ]]; then
  require_dx_login
  echo "Logged in as: $(dx whoami)"
  echo ""
fi

if [[ "$AUTO_CONFIRM" != "true" && "$TEST_MODE" != "true" ]]; then
  read -r -p "Have you validated the test extraction recently? (yes/no): " validated
  if [[ "$validated" != "yes" ]]; then
    echo "Please run ./scripts/job-02/run_single_job.sh before production."
    exit 1
  fi
  read -r -p "Type 'CONFIRM' to submit the production extraction: " confirm
  if [[ "$confirm" != "CONFIRM" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
fi

CMD=(dx run /jobs/parkukb_v2_extract_phenotypes
     -idataset_id="${DATASET_ID}"
     -ioutput_prefix="${OUTPUT_PREFIX}"
     --destination="${DESTINATION}"
     --name="${JOB_NAME}"
     --brief
     --yes)

run_command "${CMD[@]}"

echo ""
echo "Submission queued (Job 02)."
echo "Monitor progress:"
echo "  dx find jobs --name '${JOB_NAME}' --created-after=-2h"
echo "Review outputs:"
echo "  dx ls ${DESTINATION}"
echo "Expected files:"
echo "  ${DESTINATION}/${OUTPUT_PREFIX}.csv"
echo "  ${DESTINATION}/${OUTPUT_PREFIX}_plink.txt"
echo "  ${DESTINATION}/${OUTPUT_PREFIX}_incident_plink.txt"
echo "  ${DESTINATION}/${OUTPUT_PREFIX}_covariates.txt"
echo "  ${DESTINATION}/${OUTPUT_PREFIX}_summary.txt"
echo "  ${DESTINATION}/${OUTPUT_PREFIX}_data_profile.txt"
echo "  ${DESTINATION}/${OUTPUT_PREFIX}_field_manifest.csv"
