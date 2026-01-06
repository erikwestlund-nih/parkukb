#!/usr/bin/env bash
# Run a single Job 04 genotype extraction for a specified gene/cell pair.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/04_extract_bgen_regions/scripts/submit_bgen_extraction.R"
DEFAULT_MANIFEST="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

MANIFEST_DEFAULT="${JOB04_MANIFEST:-data/final/public/gene_cell_manifest_v1.0.csv}"
if [[ "$MANIFEST_DEFAULT" == /* ]]; then
  DEFAULT_MANIFEST="$MANIFEST_DEFAULT"
else
  DEFAULT_MANIFEST="${PROJECT_ROOT}/${MANIFEST_DEFAULT}"
fi

DRY_RUN=false
AUTO_CONFIRM=false
CHROMOSOME="19"
GENE="APOE"
CELL="Ast"
MANIFEST_OVERRIDE=""
DESTINATION="${JOB04_SINGLE_DESTINATION:-${DX_DEST_EXTRACT:-/outputs/extracted_genotypes}}"
TEST_DESTINATION="${JOB04_TEST_DESTINATION:-${DX_DEST_EXTRACT_TEST:-/test_outputs/extracted_genotypes}}"
TEST_MODE=false
DESTINATION_SET=false
TEMP_MANIFEST=""

usage() {
  cat <<'USAGE'
Usage: ./run_single_job.sh [options]

Submit a single Job 04 extraction on DNAnexus (default APOE/Ast, chr19).

Options:
  --chromosome <id>    Chromosome to extract (1-22, X, Y). Default: 19
  --gene <name>        Gene symbol to extract. Default: APOE
  --cell <type>        Cell type label. Default: Ast
  --manifest <path>    Override manifest CSV path (local) or dx file ID.
  --destination <path> DNAnexus folder for outputs. Default: /outputs/extracted_genotypes
  --test                Use test destination (unless --destination provided)
  --dry-run            Print commands without executing them.
  --yes                Skip interactive confirmation prompts.
  --help               Show this message.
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
    --destination)
      DESTINATION="$2"
      DESTINATION_SET=true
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

print_header "Job 04: Single Extraction (${GENE}_${CELL}, chr${CHROMOSOME})"
if [[ "$TEST_MODE" == "true" && "$DESTINATION_SET" == "false" ]]; then
  DESTINATION="$TEST_DESTINATION"
fi

print_field "Destination" "${DESTINATION}"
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
  read -r -p "Proceed with single extraction submission? (yes/no): " confirm
  if [[ "$confirm" != "yes" ]]; then
    echo "Cancelled."
    exit 0
  fi
  echo ""
fi

resolve_manifest() {
  if [[ -n "$MANIFEST_OVERRIDE" ]]; then
    MANIFEST_INPUT="$MANIFEST_OVERRIDE"
  else
    MANIFEST_INPUT="$DEFAULT_MANIFEST"
  fi

  if [[ "$MANIFEST_INPUT" == file-* ]]; then
    echo "$MANIFEST_INPUT"
    return 0
  fi

  if [[ ! -f "$MANIFEST_INPUT" ]]; then
    if [[ -f "${PROJECT_ROOT}/$MANIFEST_INPUT" ]]; then
      MANIFEST_INPUT="${PROJECT_ROOT}/$MANIFEST_INPUT"
    else
      echo "Error: Manifest file not found: $MANIFEST_INPUT"
      exit 1
    fi
  fi

  MANIFEST_INPUT="$(cd "$(dirname "$MANIFEST_INPUT")" && pwd)/$(basename "$MANIFEST_INPUT")"
  echo "$MANIFEST_INPUT"
}

MANIFEST_PATH="$(resolve_manifest)"

if [[ "$MANIFEST_PATH" == file-* ]]; then
  echo "Using provided DNAnexus manifest: $MANIFEST_PATH"
  echo "NOTE: Gene/cell filters are ignored when using a remote manifest."
  echo ""
else
  if [[ "$DRY_RUN" == "true" ]]; then
    TEMP_MANIFEST="/tmp/dry_run_manifest_${GENE}_${CELL}.csv"
    echo "[dry-run] Would create temporary manifest at ${TEMP_MANIFEST} containing ${GENE}, ${CELL}"
  else
    TEMP_MANIFEST="$(mktemp)"
    python3 - "$MANIFEST_PATH" "$GENE" "$CELL" "$TEMP_MANIFEST" <<'PY'
import csv
import sys

manifest_path, gene, cell, dest_path = sys.argv[1:5]
with open(manifest_path, newline="") as f_in, open(dest_path, "w", newline="") as f_out:
    reader = csv.reader(f_in)
    writer = csv.writer(f_out)
    header = next(reader, None)
    if header is None:
        raise SystemExit("Manifest is empty")
    writer.writerow(header)
    matched = False
    for row in reader:
        try:
            row_gene = row[0].strip('"')
            row_cell = row[1].strip('"')
        except IndexError:
            continue
        if row_gene == gene and row_cell == cell:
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
     --destination "${DESTINATION}"
)

if [[ -n "$MANIFEST_PATH" ]]; then
  CMD+=(--manifest "${MANIFEST_PATH}")
fi

run_command cd "${PROJECT_ROOT}"
run_command "${CMD[@]}"

if [[ "$DRY_RUN" != "true" ]] && ls "${PROJECT_ROOT}"/bgen_extraction_submission_*.csv >/dev/null 2>&1; then
  ensure_logs_dir
  run_command mv "${PROJECT_ROOT}"/bgen_extraction_submission_*.csv "${PROJECT_ROOT}/scripts/logs/"
  LATEST_LOG="$(ls -t "${PROJECT_ROOT}/scripts/logs"/bgen_extraction_submission_*.csv | head -1)"
  echo ""
  echo "Submission log: ${LATEST_LOG}"
  echo ""
  echo "Monitor job:"
  echo "  dx watch $(tail -n 1 "${LATEST_LOG}" | cut -d',' -f3 | tr -d '\"')"
fi

echo ""
echo "Single extraction submitted!"
