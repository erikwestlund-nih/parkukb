#!/usr/bin/env bash
# Submit a single Job 07 PRSice2 scoring run for a gene/cell combination.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/07_rebuild_prsice2_job/scripts/submit_prsice2.R"
DEFAULT_MANIFEST="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
TEST_MODE=false
CHROMOSOME="19"
GENE="APOE"
CELL="Ast"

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

MANIFEST_OVERRIDE=""
TEMP_MANIFEST=""

usage() {
  cat <<'USAGE'
Usage: ./run_single_job.sh [options]

Submit a single PRSice2 scoring job (defaults to APOE/Ast on chr19).

Options:
  --chromosome <id>        Chromosome (1-22, X, Y). Default: 19
  --gene <symbol>          Gene symbol. Default: APOE
  --cell <label>           Cell type label. Default: Ast
  --manifest <path>        Override manifest CSV or dx file ID.
  --genotypes <path>       DNAnexus folder with PLINK shards. Default: /outputs/formatted_genotypes
  --weights <path>         DNAnexus folder with harmonised weights. Default: /outputs/harmonized_weights
  --destination <path>     Output folder for PRSice2 results. Default: /outputs/prsice2_scores
  --instance-type <type>   DNAnexus instance type. Default: mem2_ssd1_v2_x16
  --prsice-version <tag>   PRSice2 release tag. Default: 2.3.5
  --clump-kb <int>         Clumping window (kb). Default: 250
  --clump-r2 <float>       Clumping r^2. Default: 0.1
  --clump-p1 <float>       Clumping p1 threshold. Default: 1.0
  --clump-p2 <float>       Clumping p2 threshold. Default: 1.0
  --p-thresholds <list>    Comma-separated thresholds. Default: 5e-8,...,1
  --threads <int>          Thread count. Default: 4
  --dry-run                Print commands without executing.
  --test                   Use /test_outputs/... folders and chr19 validation genes.
  --yes                    Skip confirmation prompts.
  --help                   Show this message.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --chromosome)
      CHROMOSOME="$2"
      shift 2
      ;;
    --gene)
      GENE="$2"
      shift 2
      ;;
    --cell)
      CELL="$2"
      shift 2
      ;;
    --manifest)
      MANIFEST_OVERRIDE="$2"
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
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --test)
      TEST_MODE=true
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

validate_chromosome() {
  case "$CHROMOSOME" in
    [1-9]|1[0-9]|2[0-2]|X|Y)
      ;;
    *)
      echo "Error: Invalid chromosome '${CHROMOSOME}'. Expected 1-22, X, or Y."
      exit 1
      ;;
  esac
}

cleanup() {
  if [[ -n "$TEMP_MANIFEST" && -f "$TEMP_MANIFEST" ]]; then
    rm -f "$TEMP_MANIFEST"
  fi
}
trap cleanup EXIT

validate_chromosome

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

print_header "Job 07: Single PRSice2 Run (${GENE}_${CELL}, chr${CHROMOSOME})"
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

if [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with PRSice2 submission? (yes/no): " confirm
  if [[ "$confirm" != "yes" ]]; then
    echo "Cancelled."
    exit 0
  fi
  echo ""
fi

resolve_manifest() {
  local manifest_input="$1"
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

MANIFEST_PATH="${MANIFEST_OVERRIDE:-$DEFAULT_MANIFEST}"
MANIFEST_PATH="$(resolve_manifest "$MANIFEST_PATH")"

if [[ "$MANIFEST_PATH" == file-* ]]; then
  echo "Using provided DNAnexus manifest: $MANIFEST_PATH"
  echo "NOTE: Gene/cell filtering is skipped for remote manifests."
  echo ""
else
  if [[ "$DRY_RUN" == "true" ]]; then
    TEMP_MANIFEST="/tmp/dry_run_prsice_manifest_${GENE}_${CELL}.csv"
    echo "[dry-run] Would create temporary manifest at ${TEMP_MANIFEST} containing ${GENE}, ${CELL}"
  else
    TEMP_MANIFEST="$(mktemp)"
    python3 - "$MANIFEST_PATH" "$GENE" "$CELL" "$TEMP_MANIFEST" <<'PY'
import csv
import sys

manifest_path, gene, cell, dest_path = sys.argv[1:5]
with open(manifest_path, newline="") as f_in, open(dest_path, "w", newline="") as f_out:
    reader = csv.DictReader(f_in)
    fieldnames = reader.fieldnames
    if fieldnames is None:
        raise SystemExit("Manifest is empty")
    writer = csv.DictWriter(f_out, fieldnames=fieldnames)
    writer.writeheader()
    matched = False
    for row in reader:
        if row.get("gene") == gene and row.get("cell_type") == cell:
            writer.writerow(row)
            matched = True
            break
    if not matched:
        raise SystemExit(f"Gene {gene} with cell {cell} not found in manifest")
PY
    echo "Created temporary manifest: ${TEMP_MANIFEST}"
  fi
  MANIFEST_PATH="$TEMP_MANIFEST"
  echo ""
fi

CMD=(Rscript "${SUBMIT_SCRIPT}"
     --chromosome "${CHROMOSOME}"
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
     --threads "${THREADS}"
)

if [[ "$TEST_MODE" == "true" ]]; then
  CMD+=(--test)
fi

run_command cd "${PROJECT_ROOT}"
run_command "${CMD[@]}"

if [[ "$DRY_RUN" != "true" ]] && ls "${PROJECT_ROOT}"/prsice2_submission_*.csv >/dev/null 2>&1; then
  ensure_logs_dir
  run_command mv "${PROJECT_ROOT}"/prsice2_submission_*.csv "${PROJECT_ROOT}/scripts/logs/"
  LATEST_LOG="$(ls -t "${PROJECT_ROOT}/scripts/logs"/prsice2_submission_*.csv | head -1)"
  echo ""
  echo "Submission log: ${LATEST_LOG}"
fi

echo ""
echo "Single PRSice2 submission complete."
