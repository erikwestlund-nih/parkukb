#!/bin/bash
# Job 07: Run PRSice2 scoring for a single gene/cell combination
# Consumes harmonised eQTL weights (Job 06) and PLINK genotypes (Job 05)

set -e -x -o pipefail

main() {
    echo "================================================================"
    echo "Job 07: PRSice2 Scoring"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "Chromosome: $chromosome"
    echo "PRSice2 version: ${prsice_version:-2.3.5}"
    echo "Clumping window (kb): ${clump_kb:-250}"
    echo "Clumping r2: ${clump_r2:-0.1}"
    echo "Clumping p1: ${clump_p1:-1.0}"
    echo "Clumping p2: ${clump_p2:-1.0}"
    echo "P-value thresholds: ${pvalue_thresholds:-5e-8,1e-6,1e-4,0.001,0.01,0.05,0.1,0.5,1}"
    echo "Threads: ${threads:-4}"
    echo ""

    # Prepare output directories
    mkdir -p /home/dnanexus/out/score_file
    mkdir -p /home/dnanexus/out/summary_table
    mkdir -p /home/dnanexus/out/log_file
    mkdir -p /home/dnanexus/out/diagnostics_file

    # Working directory
    WORKDIR="/home/dnanexus/work"
    mkdir -p "$WORKDIR"
    cd "$WORKDIR"

    echo "Downloading inputs..."
    dx-download-all-inputs --parallel
    echo ""

    # Resolve input paths
    WEIGHT_FILE=$(find /home/dnanexus/in/weight_file -type f | head -1)
    BED_FILE=$(find /home/dnanexus/in/bed_file -name "*.bed" | head -1)
    BIM_FILE=$(find /home/dnanexus/in/bim_file -name "*.bim" | head -1)
    FAM_FILE=$(find /home/dnanexus/in/fam_file -name "*.fam" | head -1)

    if [ -z "$WEIGHT_FILE" ] || [ -z "$BED_FILE" ] || [ -z "$BIM_FILE" ] || [ -z "$FAM_FILE" ]; then
        echo "ERROR: Missing required input files"
        ls -R /home/dnanexus/in
        exit 1
    fi

    echo "Weight file: $WEIGHT_FILE"
    echo "BED file: $BED_FILE"
    echo "BIM file: $BIM_FILE"
    echo "FAM file: $FAM_FILE"
    echo ""

    OUTPUT_PREFIX="${gene}_${cell_type}_prsice"
    BASE_FILE="${OUTPUT_PREFIX}_base.txt"
    DIAGNOSTICS_JSON="${OUTPUT_PREFIX}_matching_qc.json"

    # Localise inputs for container execution
    LOCAL_WEIGHT="input_weights.txt"
    LOCAL_BED="target.bed"
    LOCAL_BIM="target.bim"
    LOCAL_FAM="target.fam"

    cp "$WEIGHT_FILE" "$WORKDIR/$LOCAL_WEIGHT"
    cp "$BED_FILE" "$WORKDIR/$LOCAL_BED"
    cp "$BIM_FILE" "$WORKDIR/$LOCAL_BIM"
    cp "$FAM_FILE" "$WORKDIR/$LOCAL_FAM"

    WEIGHT_FILE="$LOCAL_WEIGHT"
    BED_FILE="$LOCAL_BED"
    BIM_FILE="$LOCAL_BIM"
    FAM_FILE="$LOCAL_FAM"

    TARGET_PREFIX="target"

    echo "Preparing weight file and allele diagnostics..."

cat > "$WORKDIR/preflight.R" <<'RSCRIPT'
#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
weight_path <- args[1]
bim_path <- args[2]
base_out <- args[3]
json_out <- args[4]
chromosome <- args[5]

weights <- fread(weight_path)
bim <- fread(bim_path,
             col.names = c("CHR", "SNP", "CM", "BP", "A1", "A2"),
             data.table = TRUE)

required_cols <- c("SNP", "CHR", "POS", "A1", "A2", "BETA", "P")
missing_cols <- setdiff(required_cols, names(weights))
if (length(missing_cols) > 0) {
  stop(sprintf(
    "Weight file missing required columns: %s",
    paste(missing_cols, collapse = ", ")
  ))
}

# Normalize chromosome labels as character to retain X/Y
weights[, CHR := as.character(CHR)]
bim[, CHR := as.character(CHR)]
weights[, CHR := sub("^chr", "", CHR, ignore.case = TRUE)]
bim[, CHR := sub("^chr", "", CHR, ignore.case = TRUE)]
weights[, `:=`(A1 = toupper(A1), A2 = toupper(A2))]
bim[, `:=`(A1 = toupper(A1), A2 = toupper(A2))]

if (chromosome != "") {
  weights <- weights[CHR == chromosome]
}

if (nrow(weights) == 0L) {
  stop("No weights remain after filtering on chromosome")
}

weights[, BP := as.integer(POS)]
bim[, BP := as.integer(BP)]

# Remove duplicates based on CHR/BP/A1/A2
weights[, dup_key := paste(CHR, BP, A1, A2, sep = ":")]
dup_count <- weights[duplicated(dup_key), .N]
if (dup_count > 0) {
  weights <- unique(weights, by = "dup_key")
}
weights[, dup_key := NULL]

# Merge on CHR/BP to evaluate matches, track allele concordance
setkey(weights, CHR, BP)
setkey(bim, CHR, BP)

matched <- bim[weights, nomatch = 0]

matched_count <- nrow(matched)
palindromic <- function(a1, a2) {
  (a1 == "A" & a2 == "T") | (a1 == "T" & a2 == "A") |
    (a1 == "C" & a2 == "G") | (a1 == "G" & a2 == "C")
}

weights[, is_palindromic := palindromic(A1, A2)]
pal_count <- weights[is_palindromic == TRUE, .N]

complement <- c("A" = "T", "T" = "A", "C" = "G", "G" = "C")

matched[, `:=`(
  wt_A1 = i.A1,
  wt_A2 = i.A2
)]

matched[, `:=`(
  concordant = (A1 == wt_A1 & A2 == wt_A2) | (A1 == wt_A2 & A2 == wt_A1),
  flip = (!is.na(complement[A1]) & !is.na(complement[A2]) &
            ((complement[A1] == wt_A1 & complement[A2] == wt_A2) |
             (complement[A1] == wt_A2 & complement[A2] == wt_A1)))
)]

allele_concordant <- sum(matched$concordant, na.rm = TRUE)
strand_flip <- sum(matched$flip, na.rm = TRUE)

diagnostics <- list(
  total_weight_snps = nrow(weights),
  total_bim_snps = nrow(bim),
  matched_snps = matched_count,
  palindromic_snps = pal_count,
  duplicate_snps_removed = as.integer(dup_count),
  allele_concordant = as.integer(allele_concordant),
  potential_strand_flips = as.integer(strand_flip),
  chromosome = chromosome
)

if (diagnostics$matched_snps == 0L) {
  stop("No overlapping SNPs between weight file and BIM target")
}

# Build export table using merged SNP identifiers from BIM
base_export <- matched[, .(
  SNP = SNP,
  CHR = CHR,
  BP = BP,
  A1 = wt_A1,
  A2 = wt_A2,
  BETA = BETA,
  P = P
)]

fwrite(base_export,
       file = base_out,
       sep = "\t",
       quote = FALSE)

writeLines(toJSON(diagnostics, pretty = TRUE, auto_unbox = TRUE), json_out)
RSCRIPT

    CONTAINER_IMAGE="${PRSICE_CONTAINER_IMAGE:-ghcr.io/jhbiostatcenter/parkukb-analysis:2.9}"
    echo "Ensuring analysis container is available: $CONTAINER_IMAGE"
    docker pull "$CONTAINER_IMAGE"

    docker run --rm \
        -v "$WORKDIR:/work" \
        -w /work \
        "$CONTAINER_IMAGE" \
        Rscript preflight.R "$WEIGHT_FILE" "$BIM_FILE" "$BASE_FILE" "$DIAGNOSTICS_JSON" "$chromosome"

    echo "Preflight checks complete."
    echo ""

    PRSICE_VERSION="${prsice_version:-2.3.5}"
    PRSICE_URL="https://github.com/choishingwan/PRSice/releases/download/${PRSICE_VERSION}/PRSice_linux.zip"
    PRSICE_BIN_DEFAULT="${PRSICE_BIN_PATH:-/opt/prsice/PRSice_linux}"
    PRSICE_R_DEFAULT="${PRSICE_R_PATH:-/opt/prsice/PRSice.R}"

    THRESHOLDS="${pvalue_thresholds:-5e-8,1e-6,1e-4,0.001,0.01,0.05,0.1,0.5,1}"
THREADS="${threads:-4}"
    CLUMP_KB="${clump_kb:-250}"
    CLUMP_R2="${clump_r2:-0.1}"
    CLUMP_P="${clump_p1:-1.0}"

cat > "$WORKDIR/execute_prsice.sh" <<EOF
#!/usr/bin/env bash
set -euo pipefail

PRSICE_BIN_DEFAULT="${PRSICE_BIN_DEFAULT}"
PRSICE_R_DEFAULT="${PRSICE_R_DEFAULT}"
PRSICE_URL="${PRSICE_URL}"

if [[ -x "\${PRSICE_BIN_DEFAULT}" && -f "\${PRSICE_R_DEFAULT}" ]]; then
  echo "Using bundled PRSice binary at \${PRSICE_BIN_DEFAULT}"
  PRSICE_BIN="\${PRSICE_BIN_DEFAULT}"
  PRSICE_R="\${PRSICE_R_DEFAULT}"
else
  echo "PRSice binary not bundled; downloading from \${PRSICE_URL}"
  curl -fsSL "\${PRSICE_URL}" -o prsice.zip
  unzip -q prsice.zip
  PRSICE_BIN="/work/PRSice_linux"
  chmod +x "\${PRSICE_BIN}"
  PRSICE_R="/work/PRSice.R"
fi

BASE_FILE="${BASE_FILE}"
TARGET_PREFIX="${TARGET_PREFIX}"
THRESHOLDS="${THRESHOLDS}"
CLUMP_KB="${CLUMP_KB}"
CLUMP_R2="${CLUMP_R2}"
CLUMP_P="${CLUMP_P}"
THREADS="${THREADS}"

Rscript "\${PRSICE_R}" \
    --prsice "\${PRSICE_BIN}" \
    --base "\${BASE_FILE}" \
    --target "\${TARGET_PREFIX}" \
    --snp SNP \
    --chr CHR \
    --bp BP \
    --A1 A1 \
    --A2 A2 \
    --stat BETA \
    --beta \
    --pvalue P \
    --clump-kb "\${CLUMP_KB}" \
    --clump-r2 "\${CLUMP_R2}" \
    --clump-p "\${CLUMP_P}" \
    --bar-levels "\${THRESHOLDS}" \
    --score sum \
    --fastscore \
    --no-regress \
    --thread "\${THREADS}" \
    --out "${OUTPUT_PREFIX}"

if [[ -f prsice.zip ]]; then
  rm -f prsice.zip
fi
if [[ -f /work/PRSice_linux && "\${PRSICE_BIN}" == "/work/PRSice_linux" ]]; then
  rm -f /work/PRSice_linux /work/PRSice.R
fi
EOF

    chmod +x "$WORKDIR/execute_prsice.sh"

    echo "Running PRSice2 inside container..."

    docker run --rm \
        -v "$WORKDIR:/work" \
        -w /work \
        "$CONTAINER_IMAGE" \
        bash ./execute_prsice.sh

    echo "PRSice2 run completed."
    echo ""

    rm -f "$WORKDIR/execute_prsice.sh"

    SCORE_FILE="${OUTPUT_PREFIX}.all_score"
    SUMMARY_FILE="${OUTPUT_PREFIX}.summary"
    PRSICE_FILE="${OUTPUT_PREFIX}.prsice"
    LOG_FILE="${OUTPUT_PREFIX}.log"

    if [ ! -f "$SCORE_FILE" ] || ([ ! -f "$SUMMARY_FILE" ] && [ ! -f "$PRSICE_FILE" ]) || [ ! -f "$LOG_FILE" ]; then
        echo "ERROR: Expected PRSice2 outputs not found."
        ls -l
        exit 1
    fi

    if [ ! -f "$SUMMARY_FILE" ] && [ -f "$PRSICE_FILE" ]; then
        cp "$PRSICE_FILE" "$SUMMARY_FILE"
    fi

    SUMMARY_TSV="${OUTPUT_PREFIX}.summary.tsv"
    mv "$SUMMARY_FILE" "$SUMMARY_TSV"

    mv "$SCORE_FILE" /home/dnanexus/out/score_file/
    mv "$SUMMARY_TSV" /home/dnanexus/out/summary_table/
    mv "$LOG_FILE" /home/dnanexus/out/log_file/
    mv "$DIAGNOSTICS_JSON" /home/dnanexus/out/diagnostics_file/

    dx-upload-all-outputs

    echo "Outputs uploaded:"
    ls -R /home/dnanexus/out
    echo ""
    echo "Job 07 completed successfully."
}

main "$@"
