#!/usr/bin/env bash
# Run a single Job 05 genotype formatting task for a gene/cell pair.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUBMIT_SCRIPT="${PROJECT_ROOT}/jobs/05_format_genotypes_for_prs/scripts/submit_formatting.R"
DEFAULT_MANIFEST="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"

source "${PROJECT_ROOT}/scripts/lib/job_utils.sh"
source "${PROJECT_ROOT}/scripts/lib/load_env.sh"

DRY_RUN=false
AUTO_CONFIRM=false
CHROMOSOME="19"
GENE="APOE"
CELL="Ast"
MANIFEST_OVERRIDE=""
SOURCE_FOLDER="${JOB05_SOURCE:-${DX_DEST_EXTRACT:-/outputs/extracted_genotypes}}"
DESTINATION_FOLDER="${JOB05_DESTINATION:-${DX_DEST_FORMAT:-/outputs/formatted_genotypes}}"
TEST_SOURCE="${JOB05_TEST_SOURCE:-${DX_DEST_EXTRACT_TEST:-/test_outputs/extracted_genotypes}}"
TEST_DESTINATION="${JOB05_TEST_DESTINATION:-${DX_DEST_FORMAT_TEST:-/test_outputs/formatted_genotypes}}"
SOURCE_SET=false
DESTINATION_SET=false
TEST_MODE=false
TEMP_MANIFEST=""

usage() {
  cat <<'USAGE'
Usage: ./run_single_job.sh [options]

Submit a single Job 05 formatting run (default APOE/Ast on chr19).

Options:
  --chromosome <id>      Chromosome to format (1-22, X, Y). Default: 19
  --gene <name>          Gene symbol to include. Default: APOE
  --cell <type>          Cell type label. Default: Ast
  --manifest <path>      Override manifest CSV (local) or dx file ID.
  --source <path>        DNAnexus folder with extracted genotypes. Default: /outputs/extracted_genotypes
  --destination <path>   DNAnexus folder for formatted outputs. Default: /outputs/formatted_genotypes
  --test                 Use test source/destination unless explicitly overridden
  --dry-run              Print commands without executing them.
  --yes                  Skip interactive confirmation prompts.
  --help                 Show this message.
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

print_header "Job 05: Single Formatting (${GENE}_${CELL}, chr${CHROMOSOME})"
print_field "Source" "${SOURCE_FOLDER}"
print_field "Destination" "${DESTINATION_FOLDER}"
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

if [[ "$AUTO_CONFIRM" != "true" ]]; then
  read -r -p "Proceed with single formatting submission? (yes/no): " confirm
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
    TEMP_MANIFEST="/tmp/dry_run_format_manifest_${GENE}_${CELL}.csv"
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
     --source "${SOURCE_FOLDER}"
     --destination "${DESTINATION_FOLDER}"
)

if [[ -n "$MANIFEST_PATH" ]]; then
  CMD+=(--manifest "${MANIFEST_PATH}")
fi

run_command cd "${PROJECT_ROOT}"
run_command "${CMD[@]}"

if [[ "$DRY_RUN" != "true" ]] && ls "${PROJECT_ROOT}"/formatting_submission_*.csv >/dev/null 2>&1; then
  ensure_logs_dir
  run_command mv "${PROJECT_ROOT}"/formatting_submission_*.csv "${PROJECT_ROOT}/scripts/logs/"
  LATEST_LOG="$(ls -t "${PROJECT_ROOT}/scripts/logs"/formatting_submission_*.csv | head -1)"
  JOB_ID="$(tail -n 1 "${LATEST_LOG}" | cut -d',' -f4 | tr -d '\"')"
  echo ""
  echo "Submission log: ${LATEST_LOG}"
  if [[ -n "$JOB_ID" ]]; then
    echo "Track job: dx watch ${JOB_ID}"
  fi
fi

echo ""
echo "Single formatting submission complete."
