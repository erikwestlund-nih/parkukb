#!/usr/bin/env bash
# Trigger the DNAnexus container smoke test (Job 01).

set -euo pipefail

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_PATH}/.." && pwd)"
APPLET_DIR="${PROJECT_ROOT}/jobs/01_create_analysis_container/test-applet"
APPLET_NAME_DEFAULT="${JOB01_TEST_APPLET_NAME:-parkukb_container_smoke_test}"
DEFAULT_CONTAINER_IMAGE="${JOB01_CONTAINER_IMAGE:-ghcr.io/jhbiostatcenter/parkukb-analysis:2.3}"

# shellcheck disable=SC1091
source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"

DRY_RUN=false
AUTO_CONFIRM=false
SKIP_BUILD=false
ASYNC=false
CONTAINER_IMAGE="${DEFAULT_CONTAINER_IMAGE}"
APPLET_NAME="${APPLET_NAME_DEFAULT}"

usage() {
  cat <<'USAGE'
Usage: ./scripts/01_run_container_smoke_test.sh [options]

Builds the Job 01 smoke-test applet (unless skipped) and runs it on DNAnexus
to validate the parkukb analysis container.

Options:
  --container-image <ref>  Container image to validate (default: env JOB01_CONTAINER_IMAGE or ghcr.io/...:2.3)
  --applet-name <name>     DNAnexus applet name (default: env JOB01_TEST_APPLET_NAME or parkukb_container_smoke_test)
  --skip-build             Skip dx build step (assumes applet already uploaded)
  --async                  Do not wait for job completion (omit --wait)
  --dry-run                Print commands without executing
  --yes                    Skip interactive confirmation
  --help                   Show this message
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --container-image)
      CONTAINER_IMAGE="$2"
      shift 2
      ;;
    --applet-name)
      APPLET_NAME="$2"
      shift 2
      ;;
    --skip-build)
      SKIP_BUILD=true
      shift
      ;;
    --async)
      ASYNC=true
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
      echo "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

print_header "Job 01: Run Container Smoke Test"
print_field "Container" "${CONTAINER_IMAGE}"
print_field "Applet" "${APPLET_NAME}"
print_field "Applet dir" "${APPLET_DIR}"
print_field "Skip build" "${SKIP_BUILD}"
print_field "Async" "${ASYNC}"
print_field "Dry run" "${DRY_RUN}"
echo ""

require_virtualenv
require_dx_cli
require_dx_login

if [[ "${SKIP_BUILD}" != "true" ]]; then
  if [[ ! -d "${APPLET_DIR}" ]]; then
    echo "ERROR: Applet directory not found: ${APPLET_DIR}"
    exit 1
  fi
  print_header "Building DNAnexus Applet"
  run_command dx build -f "${APPLET_DIR}"
  echo ""
fi

if [[ "${AUTO_CONFIRM}" != "true" ]]; then
  read -r -p "Proceed with dx run for container smoke test? (yes/no): " confirm
  if [[ "${confirm}" != "yes" ]]; then
    echo "Cancelled."
    exit 0
  fi
  echo ""
fi

print_header "Running Smoke Test"
dx_args=(
  dx run "${APPLET_NAME}"
  "-icontainer_image=${CONTAINER_IMAGE}"
  "--brief"
)

if [[ "${ASYNC}" != "true" ]]; then
  dx_args+=("--wait")
fi

run_command "${dx_args[@]}"

if [[ "${ASYNC}" != "true" && "${DRY_RUN}" != "true" ]]; then
  echo ""
  echo "Smoke test finished. Download artefacts with:"
  echo "  dx download <job-id>:smoke_test_*.log"
  echo "  dx download <job-id>:package_manifest.csv"
  echo "  dx download <job-id>:system_info.txt"
fi
