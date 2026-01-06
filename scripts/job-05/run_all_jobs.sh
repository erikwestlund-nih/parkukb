#!/usr/bin/env bash
# Run Job 05 formatting jobs in bulk or per-chromosome batches.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R"
DEFAULT_MANIFEST="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
MODE="bulk"
DESTINATION_FOLDER="${JOB05_DESTINATION:-${DX_DEST_FORMAT:-/outputs/formatted_genotypes}}"
SOURCE_FOLDER="${JOB05_SOURCE:-${DX_DEST_EXTRACT:-/outputs/extracted_genotypes}}"
TEST_DESTINATION="${JOB05_TEST_DESTINATION:-${DX_DEST_FORMAT_TEST:-/test_outputs/formatted_genotypes}}"
TEST_SOURCE="${JOB05_TEST_SOURCE:-${DX_DEST_EXTRACT_TEST:-/test_outputs/extracted_genotypes}}"
DESTINATION_SET=false
SOURCE_SET=false
CHROMOSOME_TARGET="all"
MANIFEST_OVERRIDE=""
TEST_MODE=false
SLEEP_SECONDS=5

usage() {
  cat <<'USAGE'
Usage: ./run_all_jobs.sh [options]

Submit Job 05 formatting jobs in a single bulk request or per chromosome.

Options:
  --chromosome <id|all>  Chromosome to process (default: all).
  --mode <bulk|sequential>
                         bulk: single submission, sequential: loop per chromosome.
  --manifest <path>      Override manifest CSV (local) or dx file ID.
  --source <path>        DNAnexus folder with extracted genotypes (default: /outputs/extracted_genotypes).
  --destination <path>   DNAnexus folder for formatted outputs (default: /outputs/formatted_genotypes).
  --sleep <seconds>      Pause between sequential submissions (default: 5).
  --test                 Force test mode (useful for chr19 dry runs).
  --dry-run              Print commands without executing them.
  --yes                  Skip confirmation prompts.
  --help                 Show this message.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --chromosome)
      CHROMOSOME_TARGET="$2"
      shift 2
      ;;
    --mode)
      MODE="$2"
      shift 2
      ;;
    --manifest)
      MANIFEST_OVERRIDE="$2"
      shift 2
      ;;
    --source)
      SOURCE_FOLDER="$2"
      SOURCE_SET=true
      shift 2
      ;;
    --destination)
      DESTINATION_FOLDER="$2"
      DESTINATION_SET=true
      shift 2
      ;;
    --sleep)
      SLEEP_SECONDS="$2"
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

validate_chromosome_arg() {
  if [[ "$CHROMOSOME_TARGET" == "all" ]]; then
    return 0
  fi
  case "$CHROMOSOME_TARGET" in
    [1-9]|1[0-9]|2[0-2]|X|Y)
      return 0
      ;;
  esac
  echo "Error: Invalid chromosome '${CHROMOSOME_TARGET}'. Expected all, 1-22, X, or Y."
  exit 1
}

validate_mode() {
  case "$MODE" in
    bulk|sequential)
      ;;
    *)
      echo "Error: Invalid mode '${MODE}'. Expected bulk or sequential."
      exit 1
      ;;
  esac
}

validate_chromosome_arg
validate_mode

if [[ "$CHROMOSOME_TARGET" == "19" ]]; then
  TEST_MODE=true
fi

if [[ "$TEST_MODE" == "true" ]]; then
  if [[ "$SOURCE_SET" == "false" ]]; then
    SOURCE_FOLDER="$TEST_SOURCE"
  fi
  if [[ "$DESTINATION_SET" == "false" ]]; then
    DESTINATION_FOLDER="$TEST_DESTINATION"
  fi
fi

print_header "Job 05: Batch Formatting (${MODE} mode)"
print_field "Chromosome" "${CHROMOSOME_TARGET}"
print_field "Source" "${SOURCE_FOLDER}"
print_field "Destination" "${DESTINATION_FOLDER}"
print_field "Manifest" "${MANIFEST_OVERRIDE:-none}"
print_field "Test mode" "${TEST_MODE}"
print_field "Dry run" "${DRY_RUN}"
print_applet_version "/jobs/parkukb_v2_format_genotypes"
echo ""

require_virtualenv
require_dx_cli
if [[ "$DRY_RUN" != "true" ]]; then
  require_dx_login
  echo "Logged in as: $(dx whoami)"
  echo ""
fi

is_production_run() {
  [[ "$TEST_MODE" == "false" && "$CHROMOSOME_TARGET" == "all" ]]
}

if is_production_run && [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Have you validated the chr19 formatting test? (yes/no): " validated
  if [[ "$validated" != "yes" ]]; then
    echo "Please validate chr19 before production."
    exit 1
  fi
  read -r -p "Type 'CONFIRM' to submit the full production formatting run: " confirm
  if [[ "$confirm" != "CONFIRM" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
elif [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with formatting submission? (yes/no): " confirm
  if [[ "$confirm" != "yes" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
fi

resolve_manifest() {
  local manifest_input="$1"
  if [[ -z "$manifest_input" ]]; then
    echo ""
    return 0
  fi
  if [[ "$manifest_input" == file-* ]]; then
    echo "$manifest_input"
    return 0
  fi
  if [[ ! -f "$manifest_input" ]]; then
    if [[ -f "${PROJECT_ROOT}/$manifest_input" ]]; then
      manifest_input="${PROJECT_ROOT}/$manifest_input"
    else
      echo "Error: Manifest file not found: $manifest_input"
      exit 1
    fi
  fi
  manifest_input="$(cd "$(dirname "$manifest_input")" && pwd)/$(basename "$manifest_input")"
  echo "$manifest_input"
}

MANIFEST_PATH="$(resolve_manifest "${MANIFEST_OVERRIDE:-}")"

submit_command() {
  local chromosome="$1"
  local args=(Rscript "${SUBMIT_SCRIPT}"
              --chromosome "${chromosome}"
              --source "${SOURCE_FOLDER}"
              --destination "${DESTINATION_FOLDER}")
  if [[ "$TEST_MODE" == "true" ]]; then
    args+=(--test)
  fi
  if [[ -n "$MANIFEST_PATH" ]]; then
    args+=(--manifest "${MANIFEST_PATH}")
  fi
  run_command "${args[@]}"
}

submit_bulk() {
  submit_command "${CHROMOSOME_TARGET}"
}

submit_sequential() {
  local chromosomes=()
  if [[ "$CHROMOSOME_TARGET" == "all" ]]; then
    chromosomes=(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 X Y)
  else
    chromosomes=("$CHROMOSOME_TARGET")
  fi

  local last_index=$(( ${#chromosomes[@]} - 1 ))

  for idx in "${!chromosomes[@]}"; do
    local chr="${chromosomes[$idx]}"
    print_header "Submitting chromosome ${chr}"
    submit_command "${chr}"

    if [[ "$DRY_RUN" != "true" ]]; then
      if ls "${PROJECT_ROOT}"/formatting_submission_*_chr${chr}.csv >/dev/null 2>&1; then
        ensure_logs_dir
        run_command mv "${PROJECT_ROOT}"/formatting_submission_*_chr${chr}.csv "${PROJECT_ROOT}/scripts/logs/"
      fi
    fi

    if [[ "${CHROMOSOME_TARGET}" == "all" && "${idx}" -lt "${last_index}" ]]; then
      run_command sleep "${SLEEP_SECONDS}"
    fi
  done
}

run_command cd "${PROJECT_ROOT}"

if [[ "$MODE" == "bulk" ]]; then
  submit_bulk
else
  submit_sequential
fi

if [[ "$DRY_RUN" != "true" ]] && ls "${PROJECT_ROOT}"/formatting_submission_*.csv >/dev/null 2>&1; then
  ensure_logs_dir
  run_command mv "${PROJECT_ROOT}"/formatting_submission_*.csv "${PROJECT_ROOT}/scripts/logs/"
  LATEST_LOG="$(ls -t "${PROJECT_ROOT}/scripts/logs"/formatting_submission_*.csv | head -1)"
  echo ""
  echo "Latest submission log: ${LATEST_LOG}"
fi

echo "Formatting submissions complete."
