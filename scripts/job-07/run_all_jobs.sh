#!/usr/bin/env bash
# Submit Job 07 PRSice2 scoring jobs in bulk or sequentially.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/07_rebuild_prsice2_job/scripts/submit_prsice2.R"
DEFAULT_MANIFEST="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
MODE="bulk"
CHROMOSOME_TARGET="all"
MANIFEST_PATH="${DEFAULT_MANIFEST}"
SOURCE_FOLDER="${JOB07_SOURCE:-${DX_DEST_FORMAT:-/outputs/formatted_genotypes}}"
WEIGHTS_FOLDER="${JOB07_WEIGHTS:-${DX_DEST_HARMONIZED:-/outputs/harmonized_weights}}"
DESTINATION_FOLDER="${JOB07_DESTINATION:-${DX_DEST_PRSICE2:-/outputs/prsice2_scores}}"

TEST_SOURCE="${JOB07_TEST_SOURCE:-${DX_DEST_FORMAT_TEST:-/test_outputs/formatted_genotypes}}"
TEST_WEIGHTS="${JOB07_TEST_WEIGHTS:-${DX_DEST_HARMONIZED_TEST:-/test_outputs/harmonized_weights}}"
TEST_DESTINATION="${JOB07_TEST_DESTINATION:-${DX_DEST_PRSICE2_TEST:-/test_outputs/prsice2_scores}}"

SOURCE_SET=false
WEIGHTS_SET=false
DESTINATION_SET=false

INSTANCE_TYPE="mem2_ssd1_v2_x16"
PRSICE_VERSION="2.3.5"
CLUMP_KB="250"
CLUMP_R2="0.1"
CLUMP_P1="1.0"
CLUMP_P2="1.0"
P_THRESHOLDS="5e-8,1e-6,1e-4,0.001,0.01,0.05,0.1,0.5,1"
THREADS="4"
TEST_MODE=false
SLEEP_SECONDS=5

usage() {
  cat <<'USAGE'
Usage: ./run_all_jobs.sh [options]

Submit Job 07 PRSice2 scoring runs.

Options:
  --chromosome <id|all>    Chromosome to process (default: all).
  --mode <bulk|sequential> bulk: single submission; sequential: iterate per chromosome.
  --manifest <path>        Override manifest CSV (local path).
  --genotypes <path>       DNAnexus folder with PLINK shards (default: /outputs/formatted_genotypes).
  --weights <path>         DNAnexus folder with harmonised weights (default: /outputs/harmonized_weights).
  --destination <path>     DNAnexus folder for PRSice2 outputs (default: /outputs/prsice2_scores).
  --instance-type <type>   DNAnexus instance type (default: mem2_ssd1_v2_x16).
  --prsice-version <tag>   PRSice2 release tag (default: 2.3.5).
  --clump-kb <int>         Clumping window (kb) (default: 250).
  --clump-r2 <float>       Clumping r^2 threshold (default: 0.1).
  --clump-p1 <float>       Clumping p1 threshold (default: 1.0).
  --clump-p2 <float>       Clumping p2 threshold (default: 1.0).
  --p-thresholds <list>    Comma-separated thresholds (default: 5e-8,...,1).
  --threads <int>          Thread count per job (default: 4).
  --sleep <seconds>        Pause between sequential submissions (default: 5 seconds).
  --test                   Restrict to chr19 APOE/AKT2/KEAP1 and /test_outputs paths.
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
    --weights)
      WEIGHTS_FOLDER="$2"
      WEIGHTS_SET=true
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
    --prsice-version)
      PRSICE_VERSION="$2"
      shift 2
      ;;
    --clump-kb)
      CLUMP_KB="$2"
      shift 2
      ;;
    --clump-r2)
      CLUMP_R2="$2"
      shift 2
      ;;
    --clump-p1)
      CLUMP_P1="$2"
      shift 2
      ;;
    --clump-p2)
      CLUMP_P2="$2"
      shift 2
      ;;
    --p-thresholds)
      P_THRESHOLDS="$2"
      shift 2
      ;;
    --threads)
      THREADS="$2"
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
    echo "Error: Manifest must be a local file for Job 07 (found dx id: $manifest_input)"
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
  if [[ "$WEIGHTS_SET" == "false" ]]; then
    WEIGHTS_FOLDER="$TEST_WEIGHTS"
  fi
  if [[ "$DESTINATION_SET" == "false" ]]; then
    DESTINATION_FOLDER="$TEST_DESTINATION"
  fi
fi

print_header "Job 07: PRSice2 Submissions (${MODE} mode)"
print_field "Chromosome" "${CHROMOSOME_TARGET}"
print_field "Manifest" "${MANIFEST_PATH}"
print_field "Genotypes" "${SOURCE_FOLDER}"
print_field "Weights" "${WEIGHTS_FOLDER}"
print_field "Destination" "${DESTINATION_FOLDER}"
print_field "Instance" "${INSTANCE_TYPE}"
print_field "PRSice" "${PRSICE_VERSION}"
print_field "Clump kb/r2" "${CLUMP_KB}/${CLUMP_R2}"
print_field "P thresholds" "${P_THRESHOLDS}"
print_field "Threads" "${THREADS}"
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
  read -r -p "Have you validated the chr19 PRSice2 test shard? (yes/no): " validated
  if [[ "$validated" != "yes" ]]; then
    echo "Please validate chr19 before production."
    exit 1
  fi
  read -r -p "Type 'CONFIRM' to submit the full production PRSice2 run: " confirm
  if [[ "$confirm" != "CONFIRM" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
elif [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with PRSice2 submissions? (yes/no): " confirm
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
              --weights "${WEIGHTS_FOLDER}"
              --destination "${DESTINATION_FOLDER}"
              --instance-type "${INSTANCE_TYPE}"
              --prsice-version "${PRSICE_VERSION}"
              --clump-kb "${CLUMP_KB}"
              --clump-r2 "${CLUMP_R2}"
              --clump-p1 "${CLUMP_P1}"
              --clump-p2 "${CLUMP_P2}"
              --p-thresholds "${P_THRESHOLDS}"
              --threads "${THREADS}")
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
      if ls "${PROJECT_ROOT}"/prsice2_submission_*_chr${chr}*.csv >/dev/null 2>&1; then
        ensure_logs_dir
        run_command mv "${PROJECT_ROOT}"/prsice2_submission_*_chr${chr}*.csv "${PROJECT_ROOT}/scripts/logs/"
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

if [[ "$DRY_RUN" != "true" ]] && ls "${PROJECT_ROOT}"/prsice2_submission_*.csv >/dev/null 2>&1; then
  ensure_logs_dir
  run_command mv "${PROJECT_ROOT}"/prsice2_submission_*.csv "${PROJECT_ROOT}/scripts/logs/"
  LATEST_LOG="$(ls -t "${PROJECT_ROOT}/scripts/logs"/prsice2_submission_*.csv | head -1)"
  echo ""
  echo "Latest submission log: ${LATEST_LOG}"
fi

echo "PRSice2 submissions complete."
