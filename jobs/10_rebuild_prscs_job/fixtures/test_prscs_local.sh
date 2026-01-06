#!/bin/bash
# Local test script that mimics the DNAnexus job environment
# Run this inside the Docker container to debug PRS-CS failures

set -e -x -o pipefail

echo "================================================================"
echo "Local PRS-CS Test"
echo "================================================================"

# Simulate DNAnexus environment variables
export gene="APOE"
export cell_type="Ast"
export chromosomes="19"
export phi_grid="1e-6,1e-4,1e-2"
export use_auto="true"
export num_threads="2"
export ld_reference_dir=""

# Create directory structure similar to DNAnexus
WORKDIR="/work/test_run"
mkdir -p "$WORKDIR"
cd "$WORKDIR"

# Copy test data to work directory
cp /fixtures/test_weights.txt "$WORKDIR/input_weights.txt"
cp /fixtures/test.fam "$WORKDIR/input.fam"
cp /fixtures/test_chr19.bed "$WORKDIR/geno_01.bed"
cp /fixtures/test_chr19.bim "$WORKDIR/geno_01.bim"
cp /fixtures/test_chr19.fam "$WORKDIR/geno_01.fam"

WEIGHT_FILE="input_weights.txt"
FAM_FILE="input.fam"
LOCAL_BED_FILES=("geno_01.bed")
LOCAL_BIM_FILES=("geno_01.bim")
LOCAL_FAM_FILES=("geno_01.fam")
BFILE_PREFIXES=("/work/test_run/geno_01")
BFILE_CHR=("19")

OUTPUT_PREFIX="${gene}_${cell_type}_prscs"
SUMMARY_PATH="${OUTPUT_PREFIX}_summary.tsv"
STATE_PATH="${OUTPUT_PREFIX}_state.rds"
DIAG_PATH="${OUTPUT_PREFIX}_diagnostics.json"
LOG_PATH="${OUTPUT_PREFIX}_runtime.log"
SCORE_PATH="${OUTPUT_PREFIX}.scores.tsv"
BETA_PATH="${OUTPUT_PREFIX}.betas.rds"

# Determine LD reference directory
LOCAL_LD_DIR=""
GENERATE_LD="false"
if [ -n "$ld_reference_dir" ]; then
    LOCAL_LD_DIR="$ld_reference_dir"
    echo "Using LD reference directory from input parameter: $LOCAL_LD_DIR"
else
    DEFAULT_LD_DIR="${PRSCS_REF_DIR:-/opt/prscs/ref/ldblk_1kg_eur}"
    if [ -d "$DEFAULT_LD_DIR" ]; then
        LOCAL_LD_DIR="$DEFAULT_LD_DIR"
        echo "Using default LD reference directory: $LOCAL_LD_DIR"
    else
        echo "WARNING: No LD reference directory detected; generating LD blocks from target genotypes."
        LOCAL_LD_DIR="/work/test_run/generated_ld"
        mkdir -p "$LOCAL_LD_DIR"
        GENERATE_LD="true"
    fi
fi

echo ""
echo "Configuration:"
echo "  Gene: $gene"
echo "  Cell type: $cell_type"
echo "  Chromosomes: $chromosomes"
echo "  LD directory: $LOCAL_LD_DIR"
echo "  Generate LD: $GENERATE_LD"
echo "  Threads: $num_threads"
echo ""

# Create the preflight R script
cat > "$WORKDIR/preflight_prscs.R" <<'RSCRIPT'
#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(data.table)
  library(bigsnpr)
  library(bigstatsr)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
weight_path <- args[1]
fam_path <- args[2]
bed_paths <- strsplit(args[3], ";")[[1]]
if (length(bed_paths) == 1 && bed_paths == "") bed_paths <- character(0)
bim_paths <- strsplit(args[4], ";")[[1]]
if (length(bim_paths) == 1 && bim_paths == "") bim_paths <- character(0)
chromosomes <- unlist(strsplit(args[5], "[,; ]+"))
summary_out <- args[6]
diag_out <- args[7]
state_out <- args[8]
gene <- args[9]
cell_type <- args[10]
ld_generated <- as.logical(as.integer(args[11]))
ld_prefix <- args[12]

cat("R preflight starting...\n")
cat("Weight file:", weight_path, "\n")
cat("FAM file:", fam_path, "\n")
cat("BED files:", bed_paths, "\n")
cat("BIM files:", bim_paths, "\n")
cat("Chromosomes:", chromosomes, "\n")

weights <- fread(weight_path)
required_cols <- c("SNP", "CHR", "POS", "A1", "A2", "BETA", "SE", "P")
missing_cols <- setdiff(required_cols, names(weights))
if (length(missing_cols) > 0) {
  stop("Weight file missing columns: ", paste(missing_cols, collapse = ", "))
}

cat("Weights loaded:", nrow(weights), "rows\n")

weights[, `:=`(
  CHR = sub("^chr", "", toupper(CHR)),
  A1 = toupper(A1),
  A2 = toupper(A2)
)]

if (length(chromosomes) > 0 && all(chromosomes != "")) {
  weights <- weights[CHR %in% chromosomes]
  if (nrow(weights) == 0) {
    stop("No weights remain after chromosome filtering")
  }
}

cat("After chromosome filter:", nrow(weights), "rows\n")

bim_data <- lapply(bim_paths, fread, col.names = c("CHR", "SNP", "CM", "BP", "A1", "A2"))
bim <- rbindlist(bim_data, use.names = TRUE, fill = TRUE)
bim[, `:=`(
  CHR = sub("^chr", "", toupper(CHR)),
  A1 = toupper(A1),
  A2 = toupper(A2)
)]

cat("BIM data loaded:", nrow(bim), "variants\n")

big_list <- vector("list", length(bed_paths))
for (i in seq_along(bed_paths)) {
  bed <- bed_paths[i]
  cat("Reading BED file", i, ":", bed, "\n")
  backing <- tempfile(pattern = sprintf("geno_obj_%02d_", i), tmpdir = ".")
  snp_readBed(bedfile = bed, backingfile = backing)
  big_list[[i]] <- snp_attach(paste0(backing, ".rds"))
}

obj.bigSNP <- if (length(big_list) == 1) big_list[[1]] else do.call(snp_cbind, big_list)
cat("bigSNP object created with", ncol(obj.bigSNP$genotypes), "variants\n")

sumstats <- data.table(
  chr = sub("^chr", "", toupper(weights$CHR)),
  pos = weights$POS,
  beta = weights$BETA,
  beta_se = weights$SE,
  n_eff = if (!is.null(weights$N_eff)) weights$N_eff else 424,
  p = weights$P,
  a1 = weights$A1,
  a0 = weights$A2,
  rsid = weights$SNP
)

map_df <- data.table(
  chr = sub("^chr", "", toupper(obj.bigSNP$map$chromosome)),
  pos = obj.bigSNP$map$physical.pos,
  rsid = obj.bigSNP$map$marker.ID,
  a1 = obj.bigSNP$map$allele1,
  a0 = obj.bigSNP$map$allele2
)

cat("Matching SNPs...\n")
info_snp <- snp_match(sumstats, map_df)
ind_keep <- info_snp$`_NUM_ID_`
if (length(ind_keep) == 0) stop("No overlapping SNPs after snp_match.")

cat("Matched", length(ind_keep), "SNPs\n")

summary_dt <- data.table(
  CHR = info_snp$chr,
  SNP = info_snp$rsid,
  BP = info_snp$pos,
  A1 = info_snp$a1,
  A2 = info_snp$a0,
  BETA = info_snp$beta,
  SE = info_snp$beta_se,
  P = info_snp$p,
  N = info_snp$n_eff
)
fwrite(summary_dt, summary_out, sep = "\t", quote = FALSE)

original_idx <- match(info_snp$rsid, sumstats$rsid)
flip_count <- sum(!is.na(original_idx) & info_snp$a1 != sumstats$a1[original_idx])
swap_count <- sum(!is.na(original_idx) & info_snp$a0 != sumstats$a0[original_idx])

diag <- list(
  gene = gene,
  cell_type = cell_type,
  chromosomes = chromosomes,
  total_weight_snps = nrow(sumstats),
  matched_snps = nrow(info_snp),
  unmatched_snps = nrow(sumstats) - nrow(info_snp),
  flipped_alleles = flip_count,
  swapped_alleles = swap_count,
  n_eff_mean = mean(info_snp$n_eff),
  n_eff_sd = sd(info_snp$n_eff),
  ld_reference_generated = ld_generated,
  ld_reference_prefix = if (ld_prefix == "") NA else ld_prefix
)
write_json(diag, diag_out, pretty = TRUE, auto_unbox = TRUE)

state <- list(
  bigsnp_paths = sapply(big_list, function(x) sub("\\.bk$", ".rds", x$genotypes$backingfile)),
  ind_keep = ind_keep,
  info_snp = data.table(SNP = info_snp$rsid, CHR = info_snp$chr, POS = info_snp$pos, A1 = info_snp$a1, A2 = info_snp$a0, N = info_snp$n_eff),
  fam = obj.bigSNP$fam,
  center = obj.bigSNP$center,
  scale = obj.bigSNP$scale
)
saveRDS(state, file = state_out)

cat("Preflight complete!\n")
RSCRIPT

BED_JOIN=$(IFS=';'; echo "${LOCAL_BED_FILES[*]}")
BIM_JOIN=$(IFS=';'; echo "${LOCAL_BIM_FILES[*]}")

LD_FLAG=0
if [ "$GENERATE_LD" = "true" ]; then
    LD_FLAG=1
fi

echo "Running preflight R script..."
Rscript preflight_prscs.R \
    "$WEIGHT_FILE" \
    "$FAM_FILE" \
    "$BED_JOIN" \
    "$BIM_JOIN" \
    "${chromosomes}" \
    "$SUMMARY_PATH" \
    "$DIAG_PATH" \
    "$STATE_PATH" \
    "$gene" \
    "$cell_type" \
    "$LD_FLAG" \
    "$LOCAL_LD_DIR" \
    2>&1 | tee "$LOG_PATH"

echo ""
echo "Preflight completed. Checking output files..."
ls -lh "$SUMMARY_PATH" "$DIAG_PATH" "$STATE_PATH" 2>&1 || echo "Some files missing"

echo ""
echo "================================================================"
echo "Test completed. Check output files in $WORKDIR"
echo "================================================================"
