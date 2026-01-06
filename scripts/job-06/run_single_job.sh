#!/usr/bin/env bash
# Run a single Job 06 harmonization task for a specific gene/cell pair.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/06_eqtl_harmonization/scripts/submit_harmonization.R"
DEFAULT_MANIFEST="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
CHROMOSOME="19"
GENE="APOE"
CELL="Ast"
SOURCE_FOLDER="${JOB06_SOURCE:-${DX_DEST_FORMAT:-/outputs/formatted_genotypes}}"
DESTINATION_FOLDER="${JOB06_DESTINATION:-${DX_DEST_HARMONIZED:-/outputs/harmonized_weights}}"
TEST_SOURCE="${JOB06_TEST_SOURCE:-${DX_DEST_FORMAT_TEST:-/test_outputs/formatted_genotypes}}"
TEST_DESTINATION="${JOB06_TEST_DESTINATION:-${DX_DEST_HARMONIZED_TEST:-/test_outputs/harmonized_weights}}"
SOURCE_SET=false
DESTINATION_SET=false
TEST_MODE=false
MANIFEST_OVERRIDE=""
INSTANCE_TYPE="mem1_ssd1_v2_x2"
AF_THRESHOLD="0.20"
PALINDROMIC_THRESHOLD="0.45"
TEMP_MANIFEST=""

usage() {
  cat <<'USAGE'
Usage: ./run_single_job.sh [options]

Submit a single Job 06 harmonization run (default APOE/Ast on chr19).

Options:
  --chromosome <id>        Chromosome to harmonize (1-22, X, Y). Default: 19
  --gene <name>            Gene symbol. Default: APOE
  --cell <type>            Cell type label. Default: Ast
  --manifest <path>        Override manifest CSV (local) or dx file ID.
  --genotypes <path>       DNAnexus folder with formatted genotypes. Default: /outputs/formatted_genotypes
  --destination <path>     DNAnexus folder for harmonized weights. Default: /outputs/harmonized_weights
  --instance-type <type>   DNAnexus instance type. Default: mem1_ssd1_v2_x2
  --af-threshold <float>   Allele frequency difference threshold. Default: 0.20
  --palindromic-threshold <float>
                           Palindromic SNP AF threshold. Default: 0.45
  --dry-run                Print commands without executing them.
  --test                   Use test source/destination unless explicitly overridden
  --yes                    Skip interactive confirmation prompts.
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
  if [[ "$DESTINATION_SET" == "false" ]]; then
    DESTINATION_FOLDER="$TEST_DESTINATION"
  fi
fi

print_header "Job 06: Single Harmonization (${GENE}_${CELL}, chr${CHROMOSOME})"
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

if [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with single harmonization submission? (yes/no): " confirm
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
    TEMP_MANIFEST="/tmp/dry_run_harmonization_manifest_${GENE}_${CELL}.csv"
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
     --destination "${DESTINATION_FOLDER}"
     --instance-type "${INSTANCE_TYPE}"
     --af-threshold "${AF_THRESHOLD}"
     --palindromic-threshold "${PALINDROMIC_THRESHOLD}"
)

run_command cd "${PROJECT_ROOT}"
run_command "${CMD[@]}"

if [[ "$DRY_RUN" != "true" ]] && ls "${PROJECT_ROOT}"/harmonization_submission_*.csv >/dev/null 2>&1; then
  ensure_logs_dir
  run_command mv "${PROJECT_ROOT}"/harmonization_submission_*.csv "${PROJECT_ROOT}/scripts/logs/"
  LATEST_LOG="$(ls -t "${PROJECT_ROOT}/scripts/logs"/harmonization_submission_*.csv | head -1)"
  echo ""
  echo "Submission log: ${LATEST_LOG}"
fi

echo ""
echo "Single harmonization submission complete."
