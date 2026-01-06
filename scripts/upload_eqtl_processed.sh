#!/usr/bin/env bash
# Upload processed eQTL weight files to DNAnexus project storage and
# update the project manifest to reference the remote paths.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SRC_DIR="${PROJECT_ROOT}/data/source/public/eqtl_processed"
MANIFEST_PATH="${PROJECT_ROOT}/data/final/public/gene_cell_manifest_v1.0.csv"
LOG_DIR="${PROJECT_ROOT}/scripts/logs"

export PROJECT_ROOT
if [[ -f "${PROJECT_ROOT}/scripts/lib/load_env.sh" ]]; then
  # shellcheck disable=SC1090
  source "${PROJECT_ROOT}/scripts/lib/load_env.sh"
fi

DEST_DIR="${DX_EQTL_DEST:-/inputs/eqtl_processed}"

if [[ ! -d "${SRC_DIR}" ]]; then
  echo "ERROR: Source directory not found: ${SRC_DIR}" >&2
  exit 1
fi

if ! command -v dx >/dev/null 2>&1; then
  echo "ERROR: dx CLI not found on PATH. Activate the project virtualenv or install dx-toolkit." >&2
  exit 1
fi

PROJECT_ID="${DX_PROJECT_CONTEXT_ID:-${DX_PROJECT_ID:-}}"
if [[ -z "${PROJECT_ID}" ]]; then
  echo "ERROR: Neither DX_PROJECT_CONTEXT_ID nor DX_PROJECT_ID is set. Set one in .env or run 'dx select'." >&2
  exit 1
fi

if [[ ! -f "${MANIFEST_PATH}" ]]; then
  echo "ERROR: Manifest file not found: ${MANIFEST_PATH}" >&2
  exit 1
fi

mkdir -p "${LOG_DIR}"
timestamp="$(date '+%Y%m%d_%H%M%S')"
mapping_csv="${LOG_DIR}/eqtl_upload_${timestamp}.csv"

printf "filename,dx_file_id\n" > "${mapping_csv}"

remote_dir="${DEST_DIR}"
if [[ "${remote_dir}" != /* ]]; then
  remote_dir="/${remote_dir}"
fi

echo "================================================================"
echo "Uploading processed eQTL files to ${PROJECT_ID}:${remote_dir}/"
echo "================================================================"

dx mkdir -p "${PROJECT_ID}:${remote_dir}"

shopt -s nullglob
uploaded=0
for filepath in "${SRC_DIR}"/*; do
  if [[ -d "${filepath}" ]]; then
    continue
  fi
  filename="$(basename "${filepath}")"
  echo "Uploading ${filename}..."
  file_id="$(dx upload "${filepath}" --destination "${PROJECT_ID}:${remote_dir}/" --parents --brief)"
  printf "%s,%s\n" "${filename}" "${file_id}" >> "${mapping_csv}"
  ((uploaded++))
done
shopt -u nullglob

if [[ "${uploaded}" -eq 0 ]]; then
  echo "No files found in ${SRC_DIR}. Nothing to upload."
  exit 0
fi

echo ""
echo "Uploaded ${uploaded} files. Mapping written to ${mapping_csv}."
echo ""
echo "Updating manifest eqtl_file_id entries to point at project paths..."

export PROJECT_ROOT
export MANIFEST_PATH="${MANIFEST_PATH}"
export MAPPING_CSV="${mapping_csv}"
export DX_PROJECT_CONTEXT_ID="${PROJECT_ID}"
export DX_EQTL_DEST="${remote_dir}"

python3 <<'PY'
import csv
import os
import sys

project_root = os.environ["PROJECT_ROOT"]
project_id = os.environ["DX_PROJECT_CONTEXT_ID"]
dest_dir = os.environ.get("DX_EQTL_DEST", "/inputs/eqtl_processed")
if not dest_dir.startswith("/"):
    dest_dir = "/" + dest_dir

manifest_path = os.environ["MANIFEST_PATH"]
mapping_path = os.environ["MAPPING_CSV"]

mapping = {}
with open(mapping_path, newline="") as fh:
    reader = csv.DictReader(fh)
    for row in reader:
        mapping[row["filename"]] = row["dx_file_id"]

tmp_path = manifest_path + ".tmp"
backup_path = manifest_path + ".bak"

with open(manifest_path, newline="") as fh_in, open(tmp_path, "w", newline="") as fh_out:
    reader = csv.DictReader(fh_in)
    fieldnames = reader.fieldnames
    writer = csv.DictWriter(fh_out, fieldnames=fieldnames)
    writer.writeheader()
    for row in reader:
        local_path = row.get("eqtl_local_path") or ""
        if local_path in ("", "NA", "na", None):
            local_path = ""
        filename = os.path.basename(local_path) if local_path else ""
        if filename and filename in mapping:
            row["eqtl_file_id"] = f"{project_id}:{dest_dir}/{filename}"
        writer.writerow(row)

if os.path.exists(backup_path):
    os.remove(backup_path)
os.replace(manifest_path, backup_path)
os.replace(tmp_path, manifest_path)

print(f"Manifest updated. Backup saved to {backup_path}.")
PY

echo ""
echo "Done. Manifest now references ${remote_dir} in project ${PROJECT_ID}."
