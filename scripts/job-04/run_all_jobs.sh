#!/usr/bin/env bash
# Run Job 04 genotype extraction in chunked chromosome batches.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/04_extract_bgen_regions/scripts/submit_chromosome_chunked.R"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
MODE="bulk"  # bulk = one R invocation, sequential = per chromosome
DESTINATION="${JOB04_DESTINATION:-${DX_DEST_EXTRACT:-/outputs/extracted_genotypes}}"
TEST_DESTINATION="${JOB04_TEST_DESTINATION:-${DX_DEST_EXTRACT_TEST:-/test_outputs/extracted_genotypes}}"
DESTINATION_SET=false
CHROMOSOME_TARGET="all"
TEST_MODE=false
SLEEP_SECONDS=5
CHUNK_SIZE="${JOB04_CHUNK_SIZE:-32}"
PARALLEL_JOBS="${JOB04_PARALLEL_JOBS:-8}"
INSTANCE_TYPE="${JOB04_INSTANCE_TYPE:-mem1_ssd2_v2_x8}"
MANIFEST_PATH="${JOB04_MANIFEST:-data/final/public/gene_cell_manifest_v1.0.csv}"

usage() {
  cat <<'USAGE'
Usage: ./run_all_jobs.sh [options]

Submit chunked chromosome batches for Job 04 (BGEN extraction).

Options:
  --chromosome <id|all>   Chromosome to process (default: all).
  --mode <bulk|sequential>
                          bulk: submit in one invocation (default)
                          sequential: iterate per chromosome with pauses
  --destination <path>    DNAnexus output base (default: /outputs/extracted_genotypes)
  --chunk-size <n>        Gene/cell combos per swiss-army-knife job (default: 32)
  --parallel <n>          Parallel extractions inside each job (default: 8)
  --instance-type <type>  DNAnexus instance for batch jobs (default: mem1_ssd2_v2_x8)
  --manifest <path>       Manifest CSV path (default: data/final/public/gene_cell_manifest_v1.0.csv)
  --sleep <seconds>       Pause between sequential submissions (default: 5)
  --test                  Restrict to chr19 test genes (APOE/AKT2/KEAP1)
  --dry-run               Print commands without executing them
  --yes                   Skip confirmation prompts
  --help                  Show this message
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --chromosome)
      CHROMOSOME_TARGET="$2"; shift 2;;
    --mode)
      MODE="$2"; shift 2;;
    --destination)
      DESTINATION="$2"; DESTINATION_SET=true; shift 2;;
    --chunk-size)
      CHUNK_SIZE="$2"; shift 2;;
    --parallel)
      PARALLEL_JOBS="$2"; shift 2;;
    --instance-type)
      INSTANCE_TYPE="$2"; shift 2;;
    --manifest)
      MANIFEST_PATH="$2"; shift 2;;
    --sleep)
      SLEEP_SECONDS="$2"; shift 2;;
    --test)
      TEST_MODE=true; shift;;
    --dry-run)
      DRY_RUN=true; shift;;
    --yes)
      AUTO_CONFIRM=true; shift;;
    --help|-h)
      usage; exit 0;;
    *)
      echo "Error: Unknown option $1"; echo ""; usage; exit 1;;
  esac
done

if [[ "$MANIFEST_PATH" != file-* ]]; then
  if [[ "$MANIFEST_PATH" != /* ]]; then
    MANIFEST_PATH="${PROJECT_ROOT}/${MANIFEST_PATH}"
  fi
fi

validate_chromosome() {
  if [[ "$1" == "all" ]]; then
    return 0
  fi
  case "$1" in
    [1-9]|1[0-9]|2[0-2]|X|Y) return 0 ;;
    *) echo "Invalid chromosome '$1' (expected 1-22, X, Y, or all)"; exit 1 ;;
  esac
}

validate_mode() {
  case "$1" in
    bulk|sequential) return 0;;
    *) echo "Invalid mode '$1' (expected bulk or sequential)"; exit 1;;
  esac
}

validate_chromosome "$CHROMOSOME_TARGET"
validate_mode "$MODE"

if [[ "$CHROMOSOME_TARGET" == "19" ]]; then
  TEST_MODE=true
fi

if [[ "$TEST_MODE" == "true" && "$DESTINATION_SET" == "false" ]]; then
  DESTINATION="$TEST_DESTINATION"
fi

print_header "Job 04: Chunked Extraction"
print_field "Chromosome" "${CHROMOSOME_TARGET}"
print_field "Destination" "${DESTINATION}"
print_field "Chunk size" "${CHUNK_SIZE}"
print_field "Parallel jobs" "${PARALLEL_JOBS}"
print_field "Instance" "${INSTANCE_TYPE}"
print_field "Manifest" "${MANIFEST_PATH}"
print_field "Mode" "${MODE}"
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

is_production() {
  [[ "$TEST_MODE" == "false" && "$CHROMOSOME_TARGET" == "all" ]]
}

if is_production && [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Have you successfully run the chr19 test batch? (yes/no): " validated
  if [[ "$validated" != "yes" ]]; then
    echo "Please run ./scripts/job-04/run_all_jobs.sh --chromosome 19 --test first."
    exit 1
  fi
  read -r -p "Type 'CONFIRM' to submit the full production extraction: " confirm
  if [[ "$confirm" != "CONFIRM" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
elif [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with submission? (yes/no): " confirm
  if [[ "$confirm" != "yes" ]]; then
    echo "Cancelled."
    exit 1
  fi
  echo ""
fi

submit_invocation() {
  local chromosome="$1"
  shift
  local args=(Rscript "${SUBMIT_SCRIPT}"
              --chromosome "${chromosome}"
              --destination "${DESTINATION}"
              --manifest "${MANIFEST_PATH}"
              --instance-type "${INSTANCE_TYPE}"
              --chunk-size "${CHUNK_SIZE}"
              --parallel-jobs "${PARALLEL_JOBS}")
  if [[ "$TEST_MODE" == "true" ]]; then
    args+=(--test)
  fi
  if [[ "$DRY_RUN" == "true" ]]; then
    args+=(--dry-run)
  fi
  run_command "${args[@]}"
}

run_command cd "${PROJECT_ROOT}"

if [[ "$MODE" == "bulk" ]]; then
  submit_invocation "${CHROMOSOME_TARGET}"
else
  declare -a chromosomes
  if [[ "$CHROMOSOME_TARGET" == "all" ]]; then
    chromosomes=(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 X Y)
  else
    chromosomes=("$CHROMOSOME_TARGET")
  fi

  last_index=$(( ${#chromosomes[@]} - 1 ))
  for idx in "${!chromosomes[@]}"; do
    chr="${chromosomes[$idx]}"
    print_header "Submitting chromosome ${chr}"
    submit_invocation "${chr}"
    if [[ "$CHROMOSOME_TARGET" == "all" && "$idx" -lt "$last_index" ]]; then
      run_command sleep "${SLEEP_SECONDS}"
    fi
  done
fi

echo ""
echo "Chunked submission complete."
