#!/bin/bash
# Job 08: Run LDpred2 scoring for a gene/cell combination
# Consumes harmonised weights (Job 06) and PLINK genotypes (Job 05)

set -e -x -o pipefail

main() {
    echo "================================================================"
    echo "Job 08: LDpred2 Scoring"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "Chromosomes: ${chromosomes}"
    echo "LDpred2 grid: ${ldpred2_grid:-auto}"
    echo "Threads: ${num_threads:-8}"
    echo "LD reference prefix: ${ld_reference_prefix:-<none>}"
    echo ""

    mkdir -p /home/dnanexus/out/score_table
    mkdir -p /home/dnanexus/out/diagnostics_file
    mkdir -p /home/dnanexus/out/log_file
    mkdir -p /home/dnanexus/out/posterior_file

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

    OUTPUT_PREFIX="${gene}_${cell_type}_ldpred2"
    SCORE_PATH="${OUTPUT_PREFIX}.scores.tsv"
    DIAG_PATH="${OUTPUT_PREFIX}.diagnostics.json"
    POSTERIOR_PATH="${OUTPUT_PREFIX}.posterior.rds"
    LOG_PATH="${OUTPUT_PREFIX}.runtime.log"

    LOCAL_WEIGHT="input_weights.txt"
    LOCAL_FAM="input.fam"
    cp "$WEIGHT_FILE" "$WORKDIR/$LOCAL_WEIGHT"
    cp "$FAM_FILE" "$WORKDIR/$LOCAL_FAM"
    WEIGHT_FILE="$LOCAL_WEIGHT"
    FAM_FILE="$LOCAL_FAM"

    LOCAL_BED_FILES=()
    LOCAL_BIM_FILES=()
    for idx in "${!BED_FILES[@]}"; do
        printf -v bed_name "geno_%02d.bed" "$((idx + 1))"
        printf -v bim_name "geno_%02d.bim" "$((idx + 1))"
        printf -v fam_name "geno_%02d.fam" "$((idx + 1))"
        cp "${BED_FILES[$idx]}" "$WORKDIR/$bed_name"
        cp "${BIM_FILES[$idx]}" "$WORKDIR/$bim_name"
        cp "$FAM_FILE" "$WORKDIR/$fam_name"
        LOCAL_BED_FILES+=("$bed_name")
        LOCAL_BIM_FILES+=("$bim_name")
    done

    LOCAL_LD_FILES=()
    if [ "${#LD_REF_LIST[@]}" -gt 0 ]; then
        for file in "${LD_REF_LIST[@]}"; do
            name="ldref_$(basename "$file")"
            cp "$file" "$WORKDIR/$name"
            LOCAL_LD_FILES+=("$name")
        done
    fi

    BED_JOIN=$(IFS=';'; echo "${LOCAL_BED_FILES[*]}")
    BIM_JOIN=$(IFS=';'; echo "${LOCAL_BIM_FILES[*]}")
    LD_JOIN=$(IFS=';'; echo "${LOCAL_LD_FILES[*]}")

    CONTAINER_IMAGE="${LDPRED2_CONTAINER_IMAGE:-ghcr.io/jhbiostatcenter/parkukb-analysis:2.10}"

    echo "Pulling container image: $CONTAINER_IMAGE"
    docker pull "$CONTAINER_IMAGE"

    cat > "$WORKDIR/ldpred2_runner.R" <<'RSCRIPT'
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
diag_path <- args[8]
posterior_path <- args[9]
ld_prefix <- args[10]
ld_files <- strsplit(args[11], ";")[[1]]
if (length(ld_files) == 1 && ld_files == "") ld_files <- character(0)
grid_spec <- args[12]
n_threads <- as.integer(args[13])

if (length(bed_paths) == 0 || length(bed_paths) != length(bim_paths)) {
  stop("Mismatch between bed and bim file counts")
}

options(bigstatsr.ncores = n_threads)

if (ld_prefix != "" && dir.exists(ld_prefix)) {
  ld_dir_files <- list.files(ld_prefix, pattern = "\\.[Rr][Dd][Ss]$", full.names = TRUE)
  ld_files <- unique(c(ld_files, ld_dir_files))
}

message("Loading weights from: ", weight_path)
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

if (!is.null(chromosomes) && length(chromosomes) > 0) {
  weights <- weights[CHR %in% chromosomes]
  if (nrow(weights) == 0) stop("No weights after chromosome filtering")
}

message("Converting PLINK shards to FBM format...")
big_list <- vector("list", length(bed_paths))

for (i in seq_along(bed_paths)) {
  bed <- bed_paths[i]
  bim <- bim_paths[i]
  backing <- tempfile(pattern = sprintf("geno_%02d_", i), tmpdir = ".")
  rds_path <- snp_readBed(bedfile = bed, backingfile = backing)
  big_list[[i]] <- snp_attach(rds_path)

  bim_chr <- big_list[[i]]$map$chromosome[1]
  if (!is.na(bim_chr)) {
    message(sprintf("  Shard %d: %s (%d SNPs)", i, bim_chr, nrow(big_list[[i]]$map)))
  } else {
    message(sprintf("  Shard %d: %d SNPs", i, nrow(big_list[[i]]$map)))
  }
}

obj.bigSNP <- if (length(big_list) == 1) {
  big_list[[1]]
} else {
  do.call(snp_cbind, big_list)
}

G <- obj.bigSNP$genotypes
map <- obj.bigSNP$map

sumstats <- data.table(
  chr = sub("^chr", "", toupper(weights$CHR)),
  pos = weights$POS,
  beta = weights$BETA,
  beta_se = weights$SE,
  n_eff = 1 / (weights$SE^2),
  p = weights$P,
  a1 = weights$A1,
  a0 = weights$A2,
  rsid = weights$SNP
)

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
    ref_col_map <- list(chr = "chr", pos = "pos", rsid = "rsid", a1 = "a1", a0 = "a0")
    for (named in names(ref_col_map)) {
      if (!(ref_col_map[[named]] %in% names(map_ref))) {
        stop("LD reference map missing column: ", ref_col_map[[named]])
      }
    }
    map_ref[, chr := sub("^chr", "", toupper(chr))]
    map_ref[, `:=`(a1 = toupper(a1), a0 = toupper(a0))]

    info_ref <- snp_match(sumstats, map_ref[, .(chr, pos, rsid, a1, a0)])
    if (nrow(info_ref) == 0) {
      stop("No overlapping SNPs between weights and LD reference map")
    }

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
  message("Matching alleles with snp_match (target genotypes)...")
  info_snp <- snp_match(sumstats, map_df)
  ind_keep <- info_snp$`_NUM_ID_`
}

if (length(ind_keep) == 0) stop("No overlapping SNPs between weights and target genotypes.")

message("Imputing missing dosages...")
G <- snp_fastImputeSimple(G, method = "mode", ncores = n_threads)

if (!use_ld_reference) {
  message("Computing LD correlation matrix from target genotypes...")
  infos_pos <- map_df$pos[ind_keep]
  corr0 <- snp_cor(G, ind.col = ind_keep, size = 3 / 1000, infos.pos = infos_pos, ncores = n_threads)
  message("LD matrix class: ", paste(class(corr0), collapse = ", "))
  if (inherits(corr0, "SFBM")) {
    corr <- corr0
  } else {
    tmpfile <- tempfile(tmpdir = ".")
    corr <- as_SFBM(Matrix::Matrix(corr0, sparse = TRUE), tmpfile, compact = TRUE)
  }
}

message("Running LDpred2...")

df_beta <- data.frame(
  beta = info_snp$beta,
  beta_se = info_snp$beta_se,
  n_eff = info_snp$n_eff
)

if (grid_spec == "auto") {
  ldpred_auto <- snp_ldpred2_auto(
    corr,
    df_beta = df_beta,
    h2_init = 0.5,
    allow_jump_sign = TRUE,
    burn_in = 500,
    num_iter = 1000,
    sparse = FALSE
  )
  beta_auto <- sapply(ldpred_auto, function(auto) auto$beta_est)
  chain_meta <- lapply(ldpred_auto, function(auto) {
    list(
      h2 = auto$h2_est,
      p = auto$p_est,
      n_iter = length(auto$path_h2),
      last_h2 = tail(auto$path_h2, n = 1),
      last_p = tail(auto$path_p, n = 1),
      sd_h2 = stats::sd(auto$path_h2),
      sd_p = stats::sd(auto$path_p)
    )
  })
  model_object <- ldpred_auto
} else {
  stop("Only grid_spec = 'auto' currently supported in draft LDpred2 runner.")
}

if (is.null(dim(beta_auto))) {
  beta_auto <- matrix(beta_auto, ncol = 1)
}
beta_mean <- rowMeans(beta_auto)

scores <- big_prodVec(
  G,
  beta_mean,
  ind.col = ind_keep,
  ncores = n_threads,
  center = obj.bigSNP$center[ind_keep],
  scale = obj.bigSNP$scale[ind_keep]
)

fam <- obj.bigSNP$fam
score_table <- data.table(
  FID = fam$family.ID,
  IID = fam$sample.ID,
  SCORE = scores
)
fwrite(score_table, score_path, sep = "\t", quote = FALSE)

original_idx <- match(info_snp$rsid, sumstats$rsid)
flip_count <- sum(!is.na(original_idx) & info_snp$a1 != sumstats$a1[original_idx])
swap_count <- sum(!is.na(original_idx) & info_snp$a0 != sumstats$a0[original_idx])

diag <- list(
  gene = args[14],
  cell_type = args[15],
  chromosomes = chromosomes,
  total_weight_snps = nrow(sumstats),
  matched_snps = nrow(info_snp),
  unmatched_snps = nrow(sumstats) - nrow(info_snp),
  flipped_alleles = flip_count,
  swapped_alleles = swap_count,
  chains = chain_meta,
  ld_reference_prefix = if (ld_prefix == "") NA else ld_prefix,
  ld_reference_files = ld_files,
  n_threads = n_threads,
  grid_spec = grid_spec,
  ld_reference_used = use_ld_reference,
  ld_reference_files_provided = length(ld_files)
)

write_json(diag, diag_path, pretty = TRUE, auto_unbox = TRUE)

saveRDS(model_object, file = posterior_path)
RSCRIPT

    docker run --rm \
        -v "$WORKDIR:/work" \
        -w /work \
        "$CONTAINER_IMAGE" \
        Rscript ldpred2_runner.R \
        "$WEIGHT_FILE" \
        "$FAM_FILE" \
        "$BED_JOIN" \
        "$BIM_JOIN" \
        "${chromosomes}" \
        "$OUTPUT_PREFIX" \
        "$SCORE_PATH" \
        "$DIAG_PATH" \
        "$POSTERIOR_PATH" \
        "${ld_reference_prefix:-}" \
        "$LD_JOIN" \
        "${ldpred2_grid:-auto}" \
        "${num_threads:-8}" \
        "$gene" \
        "$cell_type" \
        | tee "$WORKDIR/$LOG_PATH"

    rm -f "$WORKDIR/ldpred2_runner.R"

    mv "$WORKDIR/$SCORE_PATH" /home/dnanexus/out/score_table/
    mv "$WORKDIR/$DIAG_PATH" /home/dnanexus/out/diagnostics_file/
    mv "$WORKDIR/$LOG_PATH" /home/dnanexus/out/log_file/
    if [ -f "$WORKDIR/$POSTERIOR_PATH" ]; then
        mv "$WORKDIR/$POSTERIOR_PATH" /home/dnanexus/out/posterior_file/
    fi

    dx-upload-all-outputs

    echo "Outputs uploaded:"
    ls -R /home/dnanexus/out
    echo ""
    echo "Job 08 completed successfully."
}

main "$@"
