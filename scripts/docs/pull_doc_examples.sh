#!/usr/bin/env bash
# Fetch representative job artefacts for documentation notebooks.
# Requires dx-toolkit authentication (dx login) and DX_PROJECT environment variable.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

usage() {
  cat <<'USAGE'
Usage: DX_PROJECT=project-XXXX ./scripts/docs/pull_doc_examples.sh <job> [options]

Downloads representative artefacts for the specified job to
data/in_progress/public/doc_examples/jobXX/.

Arguments:
  <job>              Job number (01-10)

Options (environment variables preferred to keep CLI terse):
  CHR                Chromosome to sample (default: 19)
  GENE               Gene symbol to sample (default: APOE)
  CELL               Cell type label (default: Ast)
  DEST_ROOT          Local destination (default: data/in_progress/public/doc_examples)
  DX_DEST_EXTRACT    Remote extraction root (default: /outputs/extracted_genotypes)
  DX_DEST_FORMAT     Remote formatting root (default: /outputs/formatted_genotypes)
  DX_DEST_HARMONISED Remote harmonised weights root (default: /outputs/harmonized_weights)
  DX_DEST_PRSICE2    Remote PRSice2 root (default: /outputs/prsice2_scores)
  DX_DEST_LDPRED2    Remote LDpred2 root (default: /outputs/ldpred2_scores)
  DX_DEST_LASSOSUM   Remote lassosum root (default: /outputs/lassosum_scores)
  DX_DEST_PRSCs      Remote PRS-CS root (default: /outputs/prscs_scores)

Examples:
  DX_PROJECT=project-123 ./scripts/docs/pull_doc_examples.sh 04
  DX_PROJECT=project-123 GENE=AKT2 CELL=Mon ./scripts/docs/pull_doc_examples.sh 07
USAGE
}

if [[ $# -lt 1 ]] || [[ "$1" == "--help" ]] || [[ "$1" == "-h" ]]; then
  usage
  exit 0
fi

if [[ -z "${DX_PROJECT:-}" ]]; then
  echo "Error: DX_PROJECT must be set (e.g., project-xxxx)." >&2
  exit 1
fi

JOB="$1"
CHR="${CHR:-19}"
GENE="${GENE:-APOE}"
CELL="${CELL:-Ast}"
DEST_ROOT="${DEST_ROOT:-data/in_progress/public/doc_examples}"

DX_DEST_EXTRACT="${DX_DEST_EXTRACT:-/outputs/extracted_genotypes}"
DX_DEST_FORMAT="${DX_DEST_FORMAT:-/outputs/formatted_genotypes}"
DX_DEST_HARMONISED="${DX_DEST_HARMONISED:-/outputs/harmonized_weights}"
DX_DEST_PRSICE2="${DX_DEST_PRSICE2:-/outputs/prsice2_scores}"
DX_DEST_LDPRED2="${DX_DEST_LDPRED2:-/outputs/ldpred2_scores}"
DX_DEST_LASSOSUM="${DX_DEST_LASSOSUM:-/outputs/lassosum_scores}"
DX_DEST_PRSCs="${DX_DEST_PRSCs:-/outputs/prscs_scores}"

DEST_DIR="${PROJECT_ROOT}/${DEST_ROOT}/job${JOB}"
mkdir -p "${DEST_DIR}"

download_matches() {
  local remote_path="$1"
  local pattern="$2"

  local qualified="${DX_PROJECT}:${remote_path}"
  mapfile -t file_ids < <(dx find data --path "${qualified}" --name "${pattern}" --brief)
  if [[ "${#file_ids[@]}" -eq 0 ]]; then
    echo "No matches for pattern '${pattern}' under ${qualified}"
    return
  fi
  for file_id in "${file_ids[@]}"; do
    echo "Downloading ${file_id} -> ${DEST_DIR}"
    dx download "${file_id}" --overwrite --output "${DEST_DIR}/" --mkdir
  done
}

case "${JOB}" in
  01)
    echo "Job 01 does not stage artefacts on DNAnexus. Refer to container logs via dx download <job-id>:smoke_test.log."
    ;;
  02)
    remote="${DX_DEST_PHENOTYPES:-/outputs/phenotypes}"
    download_matches "${remote}" "${GENE}_${CELL}*"
    download_matches "${remote}" "${OUTPUT_PREFIX:-pd_phenotypes}*"
    ;;
  03)
    echo "Job 03 produces manifests stored locally. Copy data/final/public/gene_cell_manifest_v1.0.csv manually if required."
    ;;
  04)
    remote="${DX_DEST_EXTRACT}/chr${CHR}"
    # NOTE: Do not download .bgen files - UK Biobank genotype data must stay on DNAnexus
    # download_matches "${remote}" "${GENE}_${CELL}.bgen"
    download_matches "${remote}/qc" "${GENE}_${CELL}_extraction_qc.txt"
    ;;
  05)
    remote="${DX_DEST_FORMAT}/chr${CHR}/${GENE}_${CELL}"
    # NOTE: Do not download genotype files (.bed/.bim/.fam) - UK Biobank data must stay on DNAnexus
    # download_matches "${remote}" "${GENE}_${CELL}.bed"
    # download_matches "${remote}" "${GENE}_${CELL}.bim"
    # download_matches "${remote}" "${GENE}_${CELL}.fam"
    download_matches "${remote}" "${GENE}_${CELL}_qc_summary.txt"
    ;;
  06)
    remote="${DX_DEST_HARMONISED}/chr${CHR}"
    download_matches "${remote}" "${GENE}_${CELL}_weights.txt"
    download_matches "${remote}" "${GENE}_${CELL}_qc_summary.txt"
    ;;
  07)
    remote="${DX_DEST_PRSICE2}/chr${CHR}"
    download_matches "${remote}" "${GENE}_${CELL}_prsice.all_score"
    download_matches "${remote}" "${GENE}_${CELL}_prsice.summary.tsv"
    download_matches "${remote}" "${GENE}_${CELL}_prsice.log"
    download_matches "${remote}" "${GENE}_${CELL}_matching_qc.json"
    ;;
  08)
    remote="${DX_DEST_LDPRED2}/chr${CHR}"
    download_matches "${remote}" "${GENE}_${CELL}_ldpred2.scores.tsv"
    download_matches "${remote}" "${GENE}_${CELL}_ldpred2.diagnostics.json"
    download_matches "${remote}" "${GENE}_${CELL}_ldpred2.runtime.log"
    ;;
  09)
    remote="${DX_DEST_LASSOSUM}/chr${CHR}"
    download_matches "${remote}" "${GENE}_${CELL}_lassosum.scores.tsv"
    download_matches "${remote}" "${GENE}_${CELL}_lassosum.diagnostics.json"
    download_matches "${remote}" "${GENE}_${CELL}_lassosum.runtime.log"
    ;;
  10)
    remote="${DX_DEST_PRSCs}/chr${CHR}"
    download_matches "${remote}" "${GENE}_${CELL}_prscs.scores.tsv"
    download_matches "${remote}" "${GENE}_${CELL}_prscs.diagnostics.json"
    download_matches "${remote}" "${GENE}_${CELL}_prscs.runtime.log"
    ;;
  *)
    echo "Unsupported job '${JOB}'. Expected 01-10." >&2
    exit 1
    ;;
esac

echo "Done. Artefacts saved under ${DEST_DIR}"
