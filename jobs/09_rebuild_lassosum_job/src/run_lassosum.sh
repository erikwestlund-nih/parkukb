#!/bin/bash
# Job 09: Run lassosum2 scoring for a gene/cell combination

set -e -x -o pipefail

main() {
    echo "================================================================"
    echo "Job 09: Lassosum Scoring"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "Chromosomes: ${chromosomes}"
    echo "Lambda grid: ${lambda_grid:-0.001,0.01,0.05,0.1,0.5,1}"
    echo "s grid: ${s_grid:-0.2,0.5,0.8,1}"
    echo "Threads: ${num_threads:-8}"
    echo "Effective sample (override): ${effective_sample_size:-<auto>}"
    echo ""

    mkdir -p /home/dnanexus/out/score_table
    mkdir -p /home/dnanexus/out/beta_file
    mkdir -p /home/dnanexus/out/diagnostics_file
    mkdir -p /home/dnanexus/out/log_file

    WORKDIR="/home/dnanexus/work"
    mkdir -p "$WORKDIR"
    cd "$WORKDIR"

    echo "Downloading inputs..."
    dx-download-all-inputs --parallel
    echo ""

    WEIGHT_FILE=$(find /home/dnanexus/in/weight_file -type f | head -1)
    FAM_FILE=$(find /home/dnanexus/in/fam_file -name "*.fam" | head -1)
    BED_FILES=($(find /home/dnanexus/in/bed_files -name "*.bed" | sort))
    BIM_FILES=($(find /home/dnanexus/in/bim_files -name "*.bim" | sort))

    LD_REF_LIST=()
    if [ -d "/home/dnanexus/in/ld_reference_files" ]; then
        LD_REF_LIST=($(find /home/dnanexus/in/ld_reference_files -type f | sort))
    fi

    if [ -z "$WEIGHT_FILE" ] || [ -z "$FAM_FILE" ]; then
        echo "ERROR: Missing weight or fam file"
        ls -R /home/dnanexus/in
        exit 1
    fi

    if [ "${#BED_FILES[@]}" -eq 0 ] || [ "${#BIM_FILES[@]}" -eq 0 ]; then
        echo "ERROR: No PLINK bed/bim files supplied"
        ls -R /home/dnanexus/in
        exit 1
    fi

    if [ "${#BED_FILES[@]}" -ne "${#BIM_FILES[@]}" ]; then
        echo "ERROR: Mismatch between number of bed and bim files"
        exit 1
    fi

    OUTPUT_PREFIX="${gene}_${cell_type}_lassosum"
    SCORE_PATH="${OUTPUT_PREFIX}.scores.tsv"
    BETA_PATH="${OUTPUT_PREFIX}.betas.rds"
    DIAG_PATH="${OUTPUT_PREFIX}.diagnostics.json"
    LOG_PATH="${OUTPUT_PREFIX}.runtime.log"

    LOCAL_WEIGHT="input_weights.txt"
    LOCAL_FAM="input.fam"
    cp "$WEIGHT_FILE" "$WORKDIR/$LOCAL_WEIGHT"
    cp "$FAM_FILE" "$WORKDIR/$LOCAL_FAM"
    WEIGHT_FILE="$LOCAL_WEIGHT"
    FAM_FILE="$LOCAL_FAM"

    LOCAL_BED_FILES=()
    LOCAL_BIM_FILES=()
    LOCAL_FAM_FILES=()
    for idx in "${!BED_FILES[@]}"; do
        printf -v bed_name "geno_%02d.bed" "$((idx + 1))"
        printf -v bim_name "geno_%02d.bim" "$((idx + 1))"
        printf -v fam_name "geno_%02d.fam" "$((idx + 1))"
        cp "${BED_FILES[$idx]}" "$WORKDIR/$bed_name"
        cp "${BIM_FILES[$idx]}" "$WORKDIR/$bim_name"
        cp "$FAM_FILE" "$WORKDIR/$fam_name"
        LOCAL_BED_FILES+=("$bed_name")
        LOCAL_BIM_FILES+=("$bim_name")
        LOCAL_FAM_FILES+=("$fam_name")
    done

    LOCAL_LD_FILES=()
    LOCAL_LD_DIR=""
    if [ -n "${ld_reference_dir:-}" ]; then
        LOCAL_LD_DIR="${ld_reference_dir}"
        echo "Using provided LD reference directory: $LOCAL_LD_DIR"
    fi
    if [ "${#LD_REF_LIST[@]}" -gt 0 ]; then
        if [ -z "$LOCAL_LD_DIR" ]; then
            LOCAL_LD_DIR="/work/ldref"
            mkdir -p "$LOCAL_LD_DIR"
        fi
        for file in "${LD_REF_LIST[@]}"; do
            name="$LOCAL_LD_DIR/$(basename "$file")"
            cp "$file" "$name"
            LOCAL_LD_FILES+=("$name")
        done
    fi
    if [ -n "${LASSOSUM_LD_PREFIX:-}" ] && [ -z "$LOCAL_LD_DIR" ]; then
        LOCAL_LD_DIR="${LASSOSUM_LD_PREFIX}"
        echo "Using LD reference directory from LASSOSUM_LD_PREFIX: $LOCAL_LD_DIR"
    fi

    BED_JOIN=$(IFS=';'; echo "${LOCAL_BED_FILES[*]}")
    BIM_JOIN=$(IFS=';'; echo "${LOCAL_BIM_FILES[*]}")
    LD_JOIN=$(IFS=';'; echo "${LOCAL_LD_FILES[*]}")
    LD_PREFIX="${LOCAL_LD_DIR}"

    CONTAINER_IMAGE="${LASSOSUM_CONTAINER_IMAGE:-ghcr.io/jhbiostatcenter/parkukb-analysis:2.10}"

    # Note: With assetDepends in dxapp.json, DNAnexus will pre-load this image from the asset
    # The docker pull will be a no-op since the image is already cached
    echo "Ensuring analysis container is available: $CONTAINER_IMAGE"
    docker pull "$CONTAINER_IMAGE"

cat > "$WORKDIR/lassosum_runner.R" <<'RSCRIPT'
#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(data.table)
  library(bigsnpr)
  library(bigstatsr)
  library(jsonlite)
  library(Matrix)
})

args <- commandArgs(trailingOnly = TRUE)
weight_path <- args[1]
fam_path <- args[2]
bed_paths <- strsplit(args[3], ";")[[1]]
if (length(bed_paths) == 1 && bed_paths == "") bed_paths <- character(0)
bim_paths <- strsplit(args[4], ";")[[1]]
if (length(bim_paths) == 1 && bim_paths == "") bim_paths <- character(0)
chromosomes <- unlist(strsplit(args[5], "[,; ]+"))
output_prefix <- args[6]
score_path <- args[7]
beta_path <- args[8]
diag_path <- args[9]
ld_prefix <- args[10]
ld_files <- strsplit(args[11], ";")[[1]]
if (length(ld_files) == 1 && ld_files == "") ld_files <- character(0)
lambda_grid <- as.numeric(strsplit(args[12], ",")[[1]])
s_grid <- as.numeric(strsplit(args[13], ",")[[1]])
n_threads <- as.integer(args[14])
override_neff <- as.numeric(args[15])
gene <- args[16]
cell_type <- args[17]

if (length(bed_paths) == 0 || length(bed_paths) != length(bim_paths)) {
  stop("Mismatch between bed and bim file counts")
}

options(bigstatsr.ncores = n_threads)

if (ld_prefix != "" && dir.exists(ld_prefix)) {
  ld_dir_files <- list.files(ld_prefix, pattern = "\\.[Rr][Dd][Ss]$", full.names = TRUE)
  ld_files <- unique(c(ld_files, ld_dir_files))
}

weights <- fread(weight_path)
required_cols <- c("SNP", "CHR", "POS", "A1", "A2", "BETA", "SE", "P")
missing_cols <- setdiff(required_cols, names(weights))
if (length(missing_cols) > 0) {
  stop("Weight file missing columns: ", paste(missing_cols, collapse = ", "))
}

weights[, `:=`(
  CHR = sub("^chr", "", toupper(CHR)),
  A1 = toupper(A1),
  A2 = toupper(A2)
)]

if (length(chromosomes) > 0) {
  weights <- weights[CHR %in% chromosomes]
  if (nrow(weights) == 0) stop("No weights after chromosome filtering")
}

big_list <- vector("list", length(bed_paths))
for (i in seq_along(bed_paths)) {
  bed <- bed_paths[i]
  backing <- tempfile(pattern = sprintf("geno_%02d_", i), tmpdir = ".")
  rds_path <- snp_readBed(bedfile = bed, backingfile = backing)
  big_list[[i]] <- snp_attach(rds_path)
}

obj.bigSNP <- if (length(big_list) == 1) big_list[[1]] else do.call(snp_cbind, big_list)
G <- obj.bigSNP$genotypes
map <- obj.bigSNP$map

sumstats <- data.table(
  chr = sub("^chr", "", toupper(weights$CHR)),
  pos = weights$POS,
  beta = weights$BETA,
  beta_se = weights$SE,
  n_eff = if (!is.null(weights$N_eff)) weights$N_eff else 1 / (weights$SE^2),
  p = weights$P,
  a1 = weights$A1,
  a0 = weights$A2,
  rsid = weights$SNP
)

if (!is.na(override_neff)) {
  sumstats[, n_eff := override_neff]
}

map_df <- data.table(
  chr = sub("^chr", "", toupper(map$chromosome)),
  pos = map$physical.pos,
  rsid = map$marker.ID,
  a1 = map$allele1,
  a0 = map$allele2
)

use_ld_reference <- FALSE
corr <- NULL
info_snp <- NULL
ind_keep <- NULL

if (length(ld_files) > 0) {
  corr_candidates <- ld_files[grepl("corr", basename(ld_files), ignore.case = TRUE) & grepl("\\.rds$", basename(ld_files))]
  map_candidates <- ld_files[grepl("map", basename(ld_files), ignore.case = TRUE) & grepl("\\.rds$", basename(ld_files))]
  if (length(corr_candidates) > 0 && length(map_candidates) > 0) {
    message("Using external LD reference files.")
    corr_ref <- readRDS(corr_candidates[1])
    map_ref <- readRDS(map_candidates[1])
    map_ref <- as.data.table(map_ref)
    setnames(map_ref, old = names(map_ref), new = tolower(names(map_ref)))
    ref_cols <- list(chr = "chr", pos = "pos", rsid = "rsid", a1 = "a1", a0 = "a0")
    for (nm in names(ref_cols)) {
      if (!(ref_cols[[nm]] %in% names(map_ref))) {
        stop("LD reference map missing column: ", ref_cols[[nm]])
      }
    }
    map_ref[, chr := sub("^chr", "", toupper(chr))]
    map_ref[, `:=`(a1 = toupper(a1), a0 = toupper(a0))]

    info_ref <- snp_match(sumstats, map_ref[, .(chr, pos, rsid, a1, a0)])
    info_target <- snp_match(sumstats, map_df)
    align_idx <- match(info_ref$rsid, info_target$rsid)
    keep <- !is.na(align_idx)
    if (!any(keep)) {
      stop("LD reference SNPs do not overlap with target genotypes")
    }

    info_ref <- info_ref[keep]
    info_target <- info_target[align_idx[keep]]
    sumstats <- sumstats[match(info_ref$rsid, sumstats$rsid)]

    ind_keep <- info_target$`_NUM_ID_`
    ref_indices <- info_ref$`_NUM_ID_`

    if (inherits(corr_ref, "SFBM")) {
      corr_sub <- corr_ref[ref_indices, ref_indices]
      if (!inherits(corr_sub, "dgCMatrix")) {
        corr_sub <- Matrix::Matrix(corr_sub, sparse = TRUE)
      }
      corr <- as_SFBM(corr_sub)
    } else {
      corr_mat <- corr_ref[ref_indices, ref_indices, drop = FALSE]
      if (!inherits(corr_mat, "dgCMatrix")) {
        corr_mat <- Matrix::Matrix(corr_mat, sparse = TRUE)
      }
      corr <- as_SFBM(corr_mat)
    }

    info_snp <- info_ref
    use_ld_reference <- TRUE
  }
}

if (!use_ld_reference) {
  info_snp <- snp_match(sumstats, map_df)
  ind_keep <- info_snp$`_NUM_ID_`
}

if (length(ind_keep) == 0) stop("No overlapping SNPs after snp_match.")

counts_before <- big_counts(G, ind.col = ind_keep)
missing_entries_before <- sum(counts_before[4, ])
missing_variants_before <- sum(counts_before[4, ] > 0)

G <- snp_fastImputeSimple(G, method = "mode", ncores = n_threads)

counts_after <- big_counts(G, ind.col = ind_keep)
missing_entries_after <- sum(counts_after[4, ])
missing_variants_after <- sum(counts_after[4, ] > 0)

if (!use_ld_reference) {
  corr <- snp_cor(G, ind.col = ind_keep, size = 3 / 1000, ncores = n_threads)
  corr <- as_SFBM(corr)
}

beta_hat <- info_snp$beta
n_eff <- info_snp$n_eff

lasso_results <- list()
score_matrix <- matrix(NA_real_, nrow = nrow(obj.bigSNP$fam), ncol = length(lambda_grid) * length(s_grid))
beta_matrix <- matrix(NA_real_, nrow = length(beta_hat), ncol = length(lambda_grid) * length(s_grid))
col_labels <- character(length(lambda_grid) * length(s_grid))

df_beta <- data.frame(
  beta = beta_hat,
  beta_se = 1 / sqrt(n_eff),
  n_eff = n_eff
)

col_idx <- 1
for (lam in lambda_grid) {
  for (s_val in s_grid) {
    delta_val <- s_val
    fit_beta <- snp_lassosum2(
      corr = corr,
      df_beta = df_beta,
      lambda = lam,
      delta = delta_val,
      nlambda = 1,
      ncores = 1
    )
    if (is.matrix(fit_beta)) {
      beta_vec <- fit_beta[, 1]
    } else {
      beta_vec <- as.numeric(fit_beta)
    }
    scores <- big_prodVec(
      G,
      beta_vec,
      ind.col = ind_keep,
      ncores = n_threads,
      center = obj.bigSNP$center[ind_keep],
      scale = obj.bigSNP$scale[ind_keep]
    )
    col_label <- sprintf("lambda_%g_s_%g", lam, s_val)
    score_matrix[, col_idx] <- scores
    beta_matrix[, col_idx] <- beta_vec
    col_labels[col_idx] <- col_label
    col_idx <- col_idx + 1
  }
}

fam <- obj.bigSNP$fam
score_dt <- data.table(FID = fam$family.ID, IID = fam$sample.ID)
score_dt <- cbind(score_dt, as.data.table(score_matrix))
setnames(score_dt, old = names(score_dt)[-(1:2)], new = col_labels)
fwrite(score_dt, score_path, sep = "\t", quote = FALSE)

saveRDS(list(
  beta = beta_matrix,
  snp_ids = info_snp$rsid,
  lambda = lambda_grid,
  s = s_grid
), file = beta_path)

original_idx <- match(info_snp$rsid, sumstats$rsid)
flip_count <- sum(!is.na(original_idx) & info_snp$a1 != sumstats$a1[original_idx])
swap_count <- sum(!is.na(original_idx) & info_snp$a0 != sumstats$a0[original_idx])

diag <- list(
  gene = gene,
  cell_type = cell_type,
  chromosomes = chromosomes,
  lambda_grid = lambda_grid,
  s_grid = s_grid,
  total_weight_snps = nrow(sumstats),
  matched_snps = nrow(info_snp),
  unmatched_snps = nrow(sumstats) - nrow(info_snp),
  flipped_alleles = flip_count,
  swapped_alleles = swap_count,
  effective_sample_override = if (is.na(override_neff)) NULL else override_neff,
  grid_stats = data.frame(
    lambda = rep(lambda_grid, each = length(s_grid)),
    s = rep(s_grid, times = length(lambda_grid)),
    mean_score = colMeans(score_matrix),
    sd_score = apply(score_matrix, 2, sd),
    matched_variants = nrow(info_snp)
  ),
  imputation = list(
    total_missing_before = missing_entries_before,
    total_missing_after = missing_entries_after,
    variants_with_missing_before = missing_variants_before,
    variants_with_missing_after = missing_variants_after
  ),
  ld_reference_used = use_ld_reference,
  ld_reference_prefix = if (ld_prefix == "") NA else ld_prefix,
  ld_reference_files = ld_files,
  ld_reference_files_provided = length(ld_files)
)

write_json(diag, diag_path, pretty = TRUE, auto_unbox = TRUE)
RSCRIPT

    docker run --rm \
        -v "$WORKDIR:/work" \
        -w /work \
        "$CONTAINER_IMAGE" \
        Rscript lassosum_runner.R \
        "$WEIGHT_FILE" \
        "$FAM_FILE" \
        "$BED_JOIN" \
        "$BIM_JOIN" \
        "${chromosomes}" \
        "$OUTPUT_PREFIX" \
        "$SCORE_PATH" \
        "$BETA_PATH" \
        "$DIAG_PATH" \
        "$LD_PREFIX" \
        "$LD_JOIN" \
        "${lambda_grid:-0.001,0.01,0.05,0.1,0.5,1}" \
        "${s_grid:-0.2,0.5,0.8,1}" \
        "${num_threads:-8}" \
        "${effective_sample_size:-NA}" \
        "$gene" \
        "$cell_type" \
        | tee "$LOG_PATH"

    rm -f "$WORKDIR/lassosum_runner.R"

    mv "$WORKDIR/$SCORE_PATH" /home/dnanexus/out/score_table/
    mv "$WORKDIR/$BETA_PATH" /home/dnanexus/out/beta_file/
    mv "$WORKDIR/$DIAG_PATH" /home/dnanexus/out/diagnostics_file/
    mv "$WORKDIR/$LOG_PATH" /home/dnanexus/out/log_file/

    dx-upload-all-outputs

    echo "Outputs uploaded:"
    ls -R /home/dnanexus/out
    echo ""
    echo "Job 09 completed successfully."
}

main "$@"
