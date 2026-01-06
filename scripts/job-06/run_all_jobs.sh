#!/usr/bin/env bash
# Run Job 06 harmonization jobs (bulk or chromosome-by-chromosome).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/06_eqtl_harmonization/scripts/submit_harmonization.R"
DEFAULT_MANIFEST="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
MODE="bulk"
CHROMOSOME_TARGET="all"
SOURCE_FOLDER="${JOB06_SOURCE:-${DX_DEST_FORMAT:-/outputs/formatted_genotypes}}"
DESTINATION_FOLDER="${JOB06_DESTINATION:-${DX_DEST_HARMONIZED:-/outputs/harmonized_weights}}"
TEST_SOURCE="${JOB06_TEST_SOURCE:-${DX_DEST_FORMAT_TEST:-/test_outputs/formatted_genotypes}}"
TEST_DESTINATION="${JOB06_TEST_DESTINATION:-${DX_DEST_HARMONIZED_TEST:-/test_outputs/harmonized_weights}}"
SOURCE_SET=false
DESTINATION_SET=false
MANIFEST_PATH="${DEFAULT_MANIFEST}"
INSTANCE_TYPE="mem1_ssd1_v2_x2"
AF_THRESHOLD="0.20"
PALINDROMIC_THRESHOLD="0.45"
TEST_MODE=false
SLEEP_SECONDS=5

usage() {
  cat <<'USAGE'
Usage: ./run_all_jobs.sh [options]

Submit Job 06 harmonization runs.

Options:
  --chromosome <id|all>    Chromosome to process (default: all).
  --mode <bulk|sequential> bulk: single submission, sequential: loop per chromosome.
  --manifest <path>        Override manifest CSV (local path).
  --genotypes <path>       DNAnexus folder with formatted genotypes (default: /outputs/formatted_genotypes).
  --destination <path>     DNAnexus folder for harmonized weights (default: /outputs/harmonized_weights).
  --instance-type <type>   DNAnexus instance type (default: mem1_ssd1_v2_x2).
  --af-threshold <float>   AF difference threshold (default: 0.20).
  --palindromic-threshold <float>
                           Palindromic SNP threshold (default: 0.45).
  --sleep <seconds>        Pause between sequential submissions (default: 5).
  --test                   Restrict to chr19 APOE/AKT2/KEAP1 combinations.
  --dry-run                Print commands without executing them.
  --yes                    Skip confirmation prompts.
  --help                   Show this message.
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
      MANIFEST_PATH="$2"
      shift 2
      ;;
    --genotypes)
      SOURCE_FOLDER="$2"
      SOURCE_SET=true
      shift 2
      ;;
    --destination)
      DESTINATION_FOLDER="$2"
      DESTINATION_SET=true
      shift 2
      ;;
    --instance-type)
      INSTANCE_TYPE="$2"
      shift 2
      ;;
    --af-threshold)
      AF_THRESHOLD="$2"
      shift 2
      ;;
    --palindromic-threshold)
      PALINDROMIC_THRESHOLD="$2"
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

resolve_manifest() {
  local manifest_input="$1"
  if [[ "$manifest_input" == file-* ]]; then
    echo "Error: Manifest must be a local file for Job 06 (found dx id: $manifest_input)"
    exit 1
  fi
  if [[ ! -f "$manifest_input" ]]; then
    if [[ -f "${PROJECT_ROOT}/$manifest_input" ]]; then
      manifest_input="${PROJECT_ROOT}/$manifest_input"
    else
      echo "Error: Manifest file not found: $manifest_input"
      exit 1
    fi
  fi
  echo "$(cd "$(dirname "$manifest_input")" && pwd)/$(basename "$manifest_input")"
}

validate_chromosome_arg
validate_mode
MANIFEST_PATH="$(resolve_manifest "$MANIFEST_PATH")"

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

print_header "Job 06: Harmonization (${MODE} mode)"
print_field "Chromosome" "${CHROMOSOME_TARGET}"
print_field "Manifest" "${MANIFEST_PATH}"
print_field "Genotypes" "${SOURCE_FOLDER}"
print_field "Destination" "${DESTINATION_FOLDER}"
print_field "Instance" "${INSTANCE_TYPE}"
print_field "AF threshold" "${AF_THRESHOLD}"
print_field "Palindromic" "${PALINDROMIC_THRESHOLD}"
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

is_production_run() {
  [[ "$TEST_MODE" == "false" && "$CHROMOSOME_TARGET" == "all" ]]
}

if is_production_run && [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Have you validated the chr19 harmonization test? (yes/no): " validated
  if [[ "$validated" != "yes" ]]; then
    echo "Please validate chr19 before production."
    exit 1
  fi
  read -r -p "Type 'CONFIRM' to submit the full production harmonization run: " confirm
  if [[ "$confirm" != "CONFIRM" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
elif [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with harmonization submission? (yes/no): " confirm
  if [[ "$confirm" != "yes" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
fi

submit_command() {
  local chromosome="$1"
  local args=(Rscript "${SUBMIT_SCRIPT}"
              --chromosome "${chromosome}"
              --manifest "${MANIFEST_PATH}"
              --genotypes "${SOURCE_FOLDER}"
              --destination "${DESTINATION_FOLDER}"
              --instance-type "${INSTANCE_TYPE}"
              --af-threshold "${AF_THRESHOLD}"
              --palindromic-threshold "${PALINDROMIC_THRESHOLD}")
  if [[ "$TEST_MODE" == "true" ]]; then
    args+=(--test)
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
      if ls "${PROJECT_ROOT}"/harmonization_submission_*_chr${chr}*.csv >/dev/null 2>&1; then
        ensure_logs_dir
        run_command mv "${PROJECT_ROOT}"/harmonization_submission_*_chr${chr}*.csv "${PROJECT_ROOT}/scripts/logs/"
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

if [[ "$DRY_RUN" != "true" ]] && ls "${PROJECT_ROOT}"/harmonization_submission_*.csv >/dev/null 2>&1; then
  ensure_logs_dir
  run_command mv "${PROJECT_ROOT}"/harmonization_submission_*.csv "${PROJECT_ROOT}/scripts/logs/"
  LATEST_LOG="$(ls -t "${PROJECT_ROOT}/scripts/logs"/harmonization_submission_*.csv | head -1)"
  echo ""
  echo "Latest submission log: ${LATEST_LOG}"
fi

echo "Harmonization submissions complete."
