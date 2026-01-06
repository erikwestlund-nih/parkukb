#!/bin/bash
# Job 10: Run PRS-CS scoring for a gene/cell combination (container-based)

set -Eeuo pipefail
IFS=$'\n\t'

log() { printf '[%s] %s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "$*"; }
trap 'st=$?; log "FATAL: $BASH_COMMAND exited with $st at line $LINENO"; exit $st' ERR

main() {
    echo "================================================================"
    echo "Job 10: PRS-CS Scoring"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "Chromosomes: ${chromosomes}"
    echo "Phi grid: ${phi_grid:-1e-6,1e-4,1e-2}"
    echo "Use auto: ${use_auto:-true}"
    echo "Threads: ${num_threads:-8}"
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

    LD_REF_FILES=()
    if [ -d "/home/dnanexus/in/ld_reference_files" ]; then
        LD_REF_FILES=($(find /home/dnanexus/in/ld_reference_files -type f | sort))
    fi
    LD_REF_DIR_INPUT="${ld_reference_dir:-}"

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

    OUTPUT_PREFIX="${gene}_${cell_type}_prscs"
    SUMMARY_PATH="${OUTPUT_PREFIX}_summary.tsv"
    STATE_PATH="${OUTPUT_PREFIX}_state.rds"
    DIAG_PATH="${OUTPUT_PREFIX}_diagnostics.json"
    LOG_PATH="${OUTPUT_PREFIX}_runtime.log"
    SCORE_PATH="${OUTPUT_PREFIX}.scores.tsv"
    BETA_PATH="${OUTPUT_PREFIX}.betas.rds"

    LOCAL_WEIGHT="input_weights.txt"
    LOCAL_FAM="input.fam"
    cp "$WEIGHT_FILE" "$WORKDIR/$LOCAL_WEIGHT"
    cp "$FAM_FILE" "$WORKDIR/$LOCAL_FAM"
    WEIGHT_FILE="$LOCAL_WEIGHT"
    FAM_FILE="$LOCAL_FAM"

    LOCAL_BED_FILES=()
    LOCAL_BIM_FILES=()
    LOCAL_FAM_FILES=()
    BFILE_PREFIXES=()
    BFILE_CHR=()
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
        prefix="/work/${bed_name%.bed}"
        chr=$(awk '{print $1; exit}' "$WORKDIR/$bim_name")
        BFILE_PREFIXES+=("$prefix")
        BFILE_CHR+=("$chr")
    done

    LOCAL_LD_DIR=""
    GENERATE_LD="false"
    if [ -n "$LD_REF_DIR_INPUT" ]; then
        LOCAL_LD_DIR="$LD_REF_DIR_INPUT"
        echo "Using LD reference directory from input parameter: $LOCAL_LD_DIR"
    elif [ "${#LD_REF_FILES[@]}" -gt 0 ]; then
        LOCAL_LD_DIR="/work/ldref"
        mkdir -p "$LOCAL_LD_DIR"
        for file in "${LD_REF_FILES[@]}"; do
            cp "$file" "$LOCAL_LD_DIR/"
        done
        echo "Copied LD reference files to $LOCAL_LD_DIR"
    else
        # Use pre-built LD reference from container
        # Preflight will remap chr:pos:ref:alt IDs to rsIDs using snpinfo file
        LOCAL_LD_DIR="${PRSCS_REF_DIR:-/opt/prscs/ref/ldblk_1kg_eur}"
        echo "Using default LD reference directory (in container): $LOCAL_LD_DIR"
        GENERATE_LD="false"
    fi

    CONTAINER_IMAGE="${PRSCS_CONTAINER_IMAGE:-ghcr.io/jhbiostatcenter/parkukb-analysis:2.10}"

    # Note: With assetDepends in dxapp.json, DNAnexus will pre-load this image from the asset
    # The docker pull will be a no-op since the image is already cached
    PRSCS_SCRIPT="${PRSCS_SCRIPT_PATH:-/opt/prscs/PRScs.py}"
    PRSCS_PYTHON="${PRSCS_PYTHON:-python3}"

    echo "Ensuring analysis container is available: $CONTAINER_IMAGE"
    docker pull "$CONTAINER_IMAGE"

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

if (length(chromosomes) > 0 && all(chromosomes != "")) {
  weights <- weights[CHR %in% chromosomes]
  if (nrow(weights) == 0) {
    stop("No weights remain after chromosome filtering")
  }
}

bim_data <- lapply(bim_paths, fread, col.names = c("CHR", "SNP", "CM", "BP", "A1", "A2"))
bim <- rbindlist(bim_data, use.names = TRUE, fill = TRUE)
bim[, `:=`(
  CHR = sub("^chr", "", toupper(CHR)),
  A1 = toupper(A1),
  A2 = toupper(A2)
)]

big_list <- vector("list", length(bed_paths))
for (i in seq_along(bed_paths)) {
  bed <- bed_paths[i]
  cat("Reading BED file", i, ":", bed, "\n")
  backing <- tempfile(pattern = sprintf("geno_obj_%02d_", i), tmpdir = ".")
  rds_path <- snp_readBed(bedfile = bed, backingfile = backing)
  big_list[[i]] <- snp_attach(rds_path)
}

obj.bigSNP <- if (length(big_list) == 1) big_list[[1]] else do.call(snp_cbind, big_list)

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

info_snp <- snp_match(sumstats, map_df)
ind_keep <- info_snp$`_NUM_ID_`
if (length(ind_keep) == 0) stop("No overlapping SNPs after snp_match.")

# CRITICAL: Both weight file and BIM use chr:pos format, NOT rsIDs
# PRS-CS LD reference uses rsIDs, so we must look them up from snpinfo_1kg_hm3
# by matching on chromosome and position

# Load LD reference snpinfo to get rsIDs
ld_ref_snpinfo <- file.path(ld_prefix, "snpinfo_1kg_hm3")
if (file.exists(ld_ref_snpinfo)) {
  cat("Loading LD reference snpinfo for rsID lookup...\n")
  ldref <- fread(ld_ref_snpinfo)
  # snpinfo columns: CHR, SNP (rsID), BP, A1, A2, MAF
  setnames(ldref, c("CHR", "SNP", "BP", "A1", "A2", "MAF"),
                  c("ld_chr", "ld_rsid", "ld_pos", "ld_a1", "ld_a2", "ld_maf"))

  cat("  LD reference total SNPs:", nrow(ldref), "\n")
  cat("  First 3 LD ref rsIDs:", paste(head(ldref$ld_rsid, 3), collapse = ", "), "\n")

  # Filter to target chromosome(s)
  target_chr <- as.integer(gsub("chr", "", chromosomes[1]))
  ldref <- ldref[ld_chr == target_chr]
  cat("  LD reference SNPs on chr", target_chr, ":", nrow(ldref), "\n")

  # Match info_snp to LD reference by position
  # Convert info_snp to data.table if not already
  info_snp <- as.data.table(info_snp)
  info_snp[, chr_num := as.integer(gsub("chr", "", chr))]
  matched <- ldref[info_snp, on = c(ld_chr = "chr_num", ld_pos = "pos"), nomatch = NA]

  # Check allele concordance (same or swapped)
  matched[, same_alleles := (a1 == ld_a1 & a0 == ld_a2) | (a1 == ld_a2 & a0 == ld_a1)]
  matched[, has_rsid := !is.na(ld_rsid) & same_alleles]

  rsid_mapped <- sum(matched$has_rsid, na.rm = TRUE)
  cat("  Mapped", rsid_mapped, "of", nrow(info_snp), "SNPs to rsIDs from LD reference\n")

  # Use rsID where available, fall back to chr:pos otherwise
  matched[, final_snp_id := ifelse(has_rsid, ld_rsid, rsid)]
  cat("  First 5 final SNP IDs:", paste(head(matched$final_snp_id, 5), collapse = ", "), "\n")

  # Build summary with mapped rsIDs
  summary_dt <- data.table(
    SNP = matched$final_snp_id,
    A1 = matched$a1,
    A2 = matched$a0,
    BETA = matched$beta,
    SE = matched$beta_se
  )

  # Save rsID mapping info for BIM update
  rsid_map <- matched[has_rsid == TRUE, .(BIM_ID = rsid, RSID = ld_rsid)]
  cat("  rsID mapping table has", nrow(rsid_map), "entries\n")

} else {
  cat("WARNING: LD reference snpinfo not found at:", ld_ref_snpinfo, "\n")
  cat("Using chr:pos format IDs (PRS-CS will likely fail to match SNPs)\n")
  summary_dt <- data.table(
    SNP = info_snp$rsid,
    A1 = info_snp$a1,
    A2 = info_snp$a0,
    BETA = info_snp$beta,
    SE = info_snp$beta_se
  )
  rsid_map <- data.table(BIM_ID = character(0), RSID = character(0))
}

cat("Summary file SNP count:", nrow(summary_dt), "\n")
cat("First 3 SNP IDs:", paste(head(summary_dt$SNP, 3), collapse = ", "), "\n")

fwrite(summary_dt, summary_out, sep = "\t", quote = FALSE)
cat("Summary file SNP count:", nrow(summary_dt), "\n")
cat("First 3 SNP IDs:", paste(head(summary_dt$SNP, 3), collapse = ", "), "\n")

# Also save full format for diagnostics
summary_full <- data.table(
  CHR = info_snp$chr,
  SNP = summary_dt$SNP,  # Final SNP IDs (rsIDs where available)
  BIM_ID = info_snp$rsid,  # Original BIM ID for debugging
  BP = info_snp$pos,
  A1 = info_snp$a1,
  A2 = info_snp$a0,
  BETA = info_snp$beta,
  SE = info_snp$beta_se,
  P = info_snp$p,
  N = info_snp$n_eff
)
fwrite(summary_full, sub("\\.tsv$", "_full.tsv", summary_out), sep = "\t", quote = FALSE)

# Count allele flips/swaps using _NUM_ID_.ss index
flip_count <- sum(info_snp$a1 != sumstats$a1[info_snp$`_NUM_ID_.ss`])
swap_count <- sum(info_snp$a0 != sumstats$a0[info_snp$`_NUM_ID_.ss`])

# Count rsID mappings
rsid_mapped_count <- if (exists("rsid_map")) nrow(rsid_map) else 0

diag <- list(
  gene = gene,
  cell_type = cell_type,
  chromosomes = chromosomes,
  total_weight_snps = nrow(sumstats),
  matched_snps = nrow(info_snp),
  unmatched_snps = nrow(sumstats) - nrow(info_snp),
  rsid_mapped = rsid_mapped_count,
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
  info_snp = data.table(SNP = summary_dt$SNP, BIM_ID = info_snp$rsid, CHR = info_snp$chr, POS = info_snp$pos, A1 = info_snp$a1, A2 = info_snp$a0, N = info_snp$n_eff),
  rsid_map = rsid_map,  # Save rsID mapping for BIM update
  fam = obj.bigSNP$fam,
  center = obj.bigSNP$center,
  scale = obj.bigSNP$scale
)
saveRDS(state, file = state_out)
RSCRIPT

    BED_JOIN=$(IFS=';'; echo "${LOCAL_BED_FILES[*]}")
    BIM_JOIN=$(IFS=';'; echo "${LOCAL_BIM_FILES[*]}")

    LD_FLAG=0
    if [ "$GENERATE_LD" = "true" ]; then
        LD_FLAG=1
    fi

    echo "================================================================"
    echo "Running preflight R script..."
    echo "  Gene: $gene"
    echo "  Cell type: $cell_type"
    echo "  Chromosomes: ${chromosomes}"
    echo "  Weight file: $WEIGHT_FILE"
    echo "  FAM file: $FAM_FILE"
    echo "  BED files: $BED_JOIN"
    echo "  BIM files: $BIM_JOIN"
    echo "================================================================"

    set +e
    docker run --rm \
        --cpus="${num_threads:-8}" \
        -e OMP_NUM_THREADS="${num_threads:-8}" \
        -e MKL_NUM_THREADS="${num_threads:-8}" \
        -e OPENBLAS_NUM_THREADS="${num_threads:-8}" \
        -e NUMEXPR_NUM_THREADS="${num_threads:-8}" \
        -v "$WORKDIR:/work" \
        -w /work \
        "$CONTAINER_IMAGE" \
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

    PREFLIGHT_EXIT_CODE=$?
    set -e

    if [ $PREFLIGHT_EXIT_CODE -ne 0 ]; then
        echo "ERROR: Preflight R script failed with exit code $PREFLIGHT_EXIT_CODE"
        echo "Log contents:"
        cat "$LOG_PATH"
        exit 1
    fi

    echo "Preflight completed successfully"
    echo "Output files:"
    ls -lh "$SUMMARY_PATH" "$DIAG_PATH" "$STATE_PATH" 2>&1 || echo "ERROR: Expected output files not found"

    # Assert preflight outputs exist and are non-empty
    test -s "$SUMMARY_PATH" || { log "ERROR: Missing summary file: $SUMMARY_PATH"; exit 10; }
    test -s "$STATE_PATH"   || { log "ERROR: Missing state file: $STATE_PATH"; exit 11; }
    test -s "$DIAG_PATH"    || { log "ERROR: Missing diagnostics: $DIAG_PATH"; exit 12; }

    # Diagnostic: Show what's actually in the summary file
    log "Summary file diagnostics:"
    log "  Lines: $(wc -l < "$SUMMARY_PATH")"
    log "  Header:"
    head -n1 "$SUMMARY_PATH"
    log "  First 3 data rows:"
    head -n4 "$SUMMARY_PATH" | tail -n3
    log "  Column count: $(head -n1 "$SUMMARY_PATH" | awk -F'\t' '{print NF}')"

    # Assert LD dir exists inside the container image
    log "Verifying LD reference directory in container..."
    docker run --rm "$CONTAINER_IMAGE" \
      bash -c "test -d /opt/prscs/ref/ldblk_1kg_eur" \
      || { log "ERROR: LD reference missing in image"; exit 13; }
    log "LD reference verified: /opt/prscs/ref/ldblk_1kg_eur"

    # Create modified BIM files with rsIDs for PRS-CS
    # PRS-CS matches SNPs by ID across summary, BIM, and LD reference
    # Our BIM uses chr:pos:ref:alt format, but LD reference uses rsIDs
    # We need to replace BIM variant IDs with rsIDs from the weight file
    log "Creating modified BIM files with rsIDs for PRS-CS..."
    cat > "$WORKDIR/create_rsid_bim.R" <<'RSCRIPT'
#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(data.table)
})

args <- commandArgs(trailingOnly = TRUE)
state_path <- args[1]
bim_paths <- strsplit(args[2], ";")[[1]]

state <- readRDS(state_path)
info_snp <- state$info_snp

cat("Loaded info_snp with", nrow(info_snp), "SNPs\n")
cat("Columns:", paste(names(info_snp), collapse = ", "), "\n")
cat("First 3 rsIDs:", paste(head(info_snp$SNP, 3), collapse = ", "), "\n")
cat("First 3 BIM IDs:", paste(head(info_snp$BIM_ID, 3), collapse = ", "), "\n")

# Create lookup from BIM_ID to rsID
id_map <- setNames(info_snp$SNP, info_snp$BIM_ID)

for (bim_path in bim_paths) {
  cat("Processing:", bim_path, "\n")
  bim <- fread(bim_path, header = FALSE, col.names = c("chr", "id", "cm", "pos", "a1", "a2"))

  # Map IDs to rsIDs where possible
  bim[, new_id := ifelse(id %in% names(id_map), id_map[id], id)]
  mapped_count <- sum(bim$new_id != bim$id)
  cat("  Mapped", mapped_count, "of", nrow(bim), "variants to rsIDs\n")

  # Write modified BIM (overwrite original)
  fwrite(bim[, .(chr, new_id, cm, pos, a1, a2)], bim_path, sep = "\t", col.names = FALSE)
  cat("  Updated:", bim_path, "\n")
}
cat("Done creating rsID BIM files\n")
RSCRIPT

    BIM_JOIN_FOR_RSID=$(IFS=';'; echo "${LOCAL_BIM_FILES[*]}")

    docker run --rm \
        --cpus="${num_threads:-8}" \
        -v "$WORKDIR:/work" \
        -w /work \
        "$CONTAINER_IMAGE" \
        Rscript create_rsid_bim.R \
        "$STATE_PATH" \
        "$BIM_JOIN_FOR_RSID" \
        2>&1 | tee -a "$LOG_PATH"

    rm -f "$WORKDIR/create_rsid_bim.R"

    # Verify BIM was updated
    log "Verifying BIM file update:"
    for bim in "${LOCAL_BIM_FILES[@]}"; do
        log "  $bim first 3 IDs: $(head -n3 "$WORKDIR/$bim" | cut -f2 | tr '\n' ' ')"
    done

    if [ "$GENERATE_LD" = "true" ]; then
        cat > "$WORKDIR/generate_ld_blocks.R" <<'RSCRIPT'
#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(data.table)
  library(bigsnpr)
  library(bigstatsr)
})

args <- commandArgs(trailingOnly = TRUE)
state_path <- args[1]
ld_dir <- args[2]
n_threads <- as.integer(args[3])

state <- readRDS(state_path)
bigsnp_list <- lapply(state$bigsnp_paths, snp_attach)
obj.bigSNP <- if (length(bigsnp_list) == 1) bigsnp_list[[1]] else do.call(snp_cbind, bigsnp_list)
G <- obj.bigSNP$genotypes
map <- obj.bigSNP$map

dir.create(ld_dir, recursive = TRUE, showWarnings = FALSE)

chromosomes <- unique(map$chromosome)
for (chr in chromosomes) {
  ind_chr <- which(map$chromosome == chr)
  if (length(ind_chr) == 0) next

  message(sprintf("Generating LD block for chromosome %s", chr))
  corr_chr <- snp_cor(G, ind.col = ind_chr, size = 3 / 1000, ncores = n_threads)

  # Save as RDS for now (PRS-CS can use pre-computed LD)
  file_rds <- sprintf("%s/ldblk_chr%s.rds", ld_dir, chr)
  saveRDS(corr_chr, file_rds)

  cm_values <- if ("genetic.dist" %in% names(map)) map$genetic.dist[ind_chr] else rep(0, length(ind_chr))
  bim_chr <- data.table(
    chr = map$chromosome[ind_chr],
    rsid = map$marker.ID[ind_chr],
    cm = cm_values,
    pos = map$physical.pos[ind_chr],
    a1 = map$allele1[ind_chr],
    a2 = map$allele2[ind_chr]
  )
  target_bim <- sprintf("%s/ldblk_target_chr%s.bim", ld_dir, chr)
  compat_bim <- sprintf("%s/ldblk_1kg_chr%s.bim", ld_dir, chr)
  fwrite(bim_chr, file = target_bim, sep = "\t", col.names = FALSE)
  fwrite(bim_chr, file = compat_bim, sep = "\t", col.names = FALSE)
}
RSCRIPT

        docker run --rm \
            -v "$WORKDIR:/work" \
            -w /work \
            "$CONTAINER_IMAGE" \
            Rscript generate_ld_blocks.R \
            "$STATE_PATH" \
            "$LOCAL_LD_DIR" \
            "${num_threads:-8}"

        rm -f "$WORKDIR/generate_ld_blocks.R"
    fi

    # Hardcode n_gwas=424 for eQTL data (matching Jobs 08/09)
    # The formula 1/(SE^2) produces unreliable tiny values for eQTL
    N_GWAS=424
    echo "Using hardcoded effective sample size (n_gwas): $N_GWAS (eQTL reference dataset size)"

    # Debug: Check for summary file existence
    echo "DEBUG: Checking for summary file at: $SUMMARY_PATH"
    if [ ! -f "$SUMMARY_PATH" ]; then
        echo "ERROR: Summary file not found at $SUMMARY_PATH"
        exit 1
    fi
    echo "DEBUG: Summary file exists, size: $(wc -l < "$SUMMARY_PATH") lines"

    # Debug: Check BFILE_PREFIXES
    echo "DEBUG: BFILE_PREFIXES count: ${#BFILE_PREFIXES[@]}"
    echo "DEBUG: BFILE_PREFIXES contents: ${BFILE_PREFIXES[*]}"
    echo "DEBUG: BFILE_CHR contents: ${BFILE_CHR[*]}"

    SHOPT_STATE=$(shopt -p nullglob || echo "shopt -u nullglob")
    shopt -s nullglob

    declare -a PHI_LABELS=()
    declare -a PHI_EFFECTS=()

    if [[ "${use_auto,,}" == "true" ]]; then
        PHI_VALUES=("auto")
    else
        IFS=',' read -ra PHI_VALUES <<< "${phi_grid:-1e-6,1e-4,1e-2}"
    fi

    for phi in "${PHI_VALUES[@]}"; do
        phi_label=$(echo "$phi" | sed 's/[^A-Za-z0-9]/_/g')
        phi_label=${phi_label,,}
        phi_out="${OUTPUT_PREFIX}_${phi_label}"
        declare -a EFFECT_FILES=()

        for idx in "${!BFILE_PREFIXES[@]}"; do
            chr="${BFILE_CHR[$idx]}"

            # Use the full summary file - PRS-CS will filter by --chrom parameter
            # No need to filter here since we removed CHR column from summary file
            summary_chr="$SUMMARY_PATH"

            log "Using summary file with $(wc -l < "$summary_chr") total lines for chr${chr}"
            log "PRS-CS will filter to chr${chr} using --chrom parameter"

            out_prefix="${phi_out}_chr${chr}"

            # PRS-CS auto mode: omit --phi entirely (it learns phi automatically)
            # PRS-CS manual mode: pass --phi=<value>
            if [[ "$phi" == "auto" ]]; then
                phi_arg=""
                phi_display="auto (phi learned from data)"
            else
                phi_arg="--phi=${phi}"
                phi_display="$phi (fixed)"
            fi

            echo "================================================================"
            echo "Running PRS-CS for chr${chr}, phi=${phi_display}"
            echo "  Container: $CONTAINER_IMAGE"
            echo "  LD reference: $LOCAL_LD_DIR"
            echo "  BIM prefix: ${BFILE_PREFIXES[$idx]}"
            echo "  Summary file: /work/$summary_chr"
            echo "  N_GWAS: $N_GWAS"
            echo "  Phi argument: ${phi_arg:-<not specified, auto mode>}"
            echo "  Output dir: /work"
            echo "  Chromosome: ${chr}"
            echo "================================================================"

            log "Summary file for PRS-CS:"
            log "  Path: $summary_chr"
            log "  Lines: $(wc -l < "$summary_chr")"
            log "  Header: $(head -n1 "$summary_chr")"
            log "  First row: $(head -n2 "$summary_chr" | tail -n1)"

            set +e  # Don't exit on error, capture it
            # PRS-CS uses --out for output prefix (not --out_dir)
            # Output file will be: {out}_pst_eff_a1_b0.5_phi{phi}_chr{chr}.txt
            docker run --rm \
                --cpus="${num_threads:-8}" \
                -e OMP_NUM_THREADS="${num_threads:-8}" \
                -e MKL_NUM_THREADS="${num_threads:-8}" \
                -e OPENBLAS_NUM_THREADS="${num_threads:-8}" \
                -e NUMEXPR_NUM_THREADS="${num_threads:-8}" \
                -v "$WORKDIR:/work" \
                -w /work \
                "$CONTAINER_IMAGE" \
                $PRSCS_PYTHON "$PRSCS_SCRIPT" \
                    --ref_dir "$LOCAL_LD_DIR" \
                    --bim_prefix "${BFILE_PREFIXES[$idx]}" \
                    --sst_file "/work/$summary_chr" \
                    --n_gwas "$N_GWAS" \
                    ${phi_arg} \
                    --out "/work/${out_prefix}" \
                    --chrom "${chr}" \
                    --seed 12345 \
                2>&1 | tee -a "$LOG_PATH"

            PRSCS_EXIT_CODE=$?
            set -e

            if [ $PRSCS_EXIT_CODE -ne 0 ]; then
                echo "ERROR: PRS-CS exited with code $PRSCS_EXIT_CODE"
                echo "Last 50 lines of log:"
                tail -50 "$LOG_PATH"
                exit 1
            fi

            log "PRS-CS docker exited with code: $PRSCS_EXIT_CODE"
            log "Checking for output files..."

            # Show what files were actually created
            log "All .txt files in work directory:"
            find "$WORKDIR" -maxdepth 2 -name "*.txt" -ls 2>&1 || log "No .txt files found"

            log "All .pst* files in work directory:"
            find "$WORKDIR" -maxdepth 2 -name "*.pst*" -ls 2>&1 || log "No .pst files found"

            # PRS-CS output filename format: {out}_pst_eff_a1_b{b}_phi{phi}_chr{chr}.txt
            # Look for any file containing _pst_eff_ and _chr{chr}
            shopt -s nullglob
            effect_candidates=("$WORKDIR"/*_pst_eff_*_chr"${chr}".txt "$WORKDIR"/*/*_pst_eff_*_chr"${chr}".txt)
            shopt -u nullglob

            found=false
            effect_file=""
            for f in "${effect_candidates[@]}"; do
                if [[ -s "$f" ]]; then
                    log "Found PRS-CS output: $f"
                    effect_file="$f"
                    found=true
                    break
                fi
            done

            if [[ "$found" = false ]]; then
                log "ERROR: No PRS-CS output found for chr${chr}"
                log "Expected pattern: *_pst_eff_*_chr${chr}.txt"
                log "Searched in: $WORKDIR and $WORKDIR/*/"
                log "Files in $WORKDIR:"
                ls -la "$WORKDIR" || true
                log "Subdirectories:"
                find "$WORKDIR" -maxdepth 2 -name "*.txt" || true
                exit 90
            fi

            EFFECT_FILES+=("$effect_file")
            rm -f "$summary_chr"
        done

        if [ "${#EFFECT_FILES[@]}" -eq 0 ]; then
            echo "ERROR: No effect files generated for phi=${phi}"
            exit 1
        fi

        aggregated="$WORKDIR/${phi_out}_effects.txt"
        # PRS-CS output has no header - add one
        # Columns: CHR, SNP, BP, A1, A2, BETA
        echo -e "CHR\tSNP\tBP\tA1\tA2\tBETA" > "$aggregated"
        for eff in "${EFFECT_FILES[@]}"; do
            # Append all data rows (PRS-CS output has no header)
            cat "$eff" >> "$aggregated"
        done
        log "Aggregated ${#EFFECT_FILES[@]} effect file(s) into $aggregated"
        log "  Lines: $(wc -l < "$aggregated")"
        log "  Header: $(head -1 "$aggregated")"
        log "  First data row: $(head -2 "$aggregated" | tail -1)"

        PHI_LABELS+=("$phi_label")
        PHI_EFFECTS+=("$aggregated")
    done

    shopt -u nullglob
    eval "$SHOPT_STATE"

cat > "$WORKDIR/prscs_finalize.R" <<'RSCRIPT'
#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(data.table)
  library(bigsnpr)
  library(bigstatsr)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
state_path <- args[1]
score_out <- args[2]
beta_out <- args[3]
diag_path <- args[4]
phi_labels <- strsplit(args[5], ";")[[1]]
phi_files <- strsplit(args[6], ";")[[1]]
n_threads <- as.integer(args[7])

if (length(phi_labels) != length(phi_files)) {
  stop("Mismatch between phi labels and effect files")
}

state <- readRDS(state_path)
bigsnp_list <- lapply(state$bigsnp_paths, snp_attach)
obj.bigSNP <- if (length(bigsnp_list) == 1) bigsnp_list[[1]] else do.call(snp_cbind, bigsnp_list)
G <- obj.bigSNP$genotypes

# Check for and impute missing values
cat("Checking for missing genotypes...\n")
na_count <- sum(is.na(G[,]))
if (na_count > 0) {
  cat("  Found", na_count, "missing values, imputing with mode...\n")
  G <- snp_fastImputeSimple(G, method = "mode", ncores = n_threads)
  cat("  Imputation complete\n")
} else {
  cat("  No missing values found\n")
}

center <- obj.bigSNP$center
scale <- obj.bigSNP$scale
fam <- obj.bigSNP$fam

info_snp <- state$info_snp
ind_keep <- state$ind_keep

options(bigstatsr.ncores = n_threads)

score_dt <- data.table(FID = fam$family.ID, IID = fam$sample.ID)
beta_list <- list()
phi_summary <- vector("list", length(phi_labels))

for (i in seq_along(phi_labels)) {
  label <- phi_labels[i]
  eff_file <- phi_files[i]
  cat("Processing effect file:", eff_file, "\n")
  eff <- fread(eff_file)
  cat("  Rows:", nrow(eff), "Columns:", ncol(eff), "\n")
  cat("  Column names:", paste(names(eff), collapse = ", "), "\n")
  setnames(eff, tolower(names(eff)))
  cat("  After lowercase:", paste(names(eff), collapse = ", "), "\n")
  if (!all(c("snp", "a1", "a2", "beta") %in% names(eff))) {
    cat("  Available columns:", paste(names(eff), collapse = ", "), "\n")
    cat("  Missing:", paste(setdiff(c("snp", "a1", "a2", "beta"), names(eff)), collapse = ", "), "\n")
    stop("Effect file ", eff_file, " missing required columns (SNP, A1, A2, BETA)")
  }

  match_idx <- match(info_snp$SNP, eff$snp)
  beta_vec <- rep(0, length(info_snp$SNP))
  matched <- !is.na(match_idx)
  beta_vec[matched] <- eff$beta[match_idx[matched]]

  beta_full <- rep(0, length(center))
  beta_full[ind_keep] <- beta_vec

  nonzero <- which(beta_full != 0)
  scores <- if (length(nonzero) == 0) {
    rep(0, nrow(fam))
  } else {
    big_prodVec(
      G,
      beta_full[nonzero],
      ind.col = nonzero,
      ncores = n_threads,
      center = center[nonzero],
      scale = scale[nonzero]
    )
  }

  col_name <- paste0("phi_", label)
  score_dt[, (col_name) := scores]
  beta_list[[col_name]] <- data.table(SNP = info_snp$SNP, CHR = info_snp$CHR, POS = info_snp$POS, BETA = beta_vec)

  phi_summary[[i]] <- list(
    label = col_name,
    matched_variants = sum(matched),
    phi_value = if (label == "auto") NA else label
  )
}

fwrite(score_dt, score_out, sep = "\t", quote = FALSE)
saveRDS(beta_list, file = beta_out)

diag <- fromJSON(diag_path)
diag$phi_summaries <- phi_summary
write_json(diag, diag_path, pretty = TRUE, auto_unbox = TRUE)
RSCRIPT

    PHI_LABEL_STR=$(IFS=';'; echo "${PHI_LABELS[*]}")
    # Convert host paths to container paths (WORKDIR -> /work)
    # Use ${var#pattern} to strip WORKDIR prefix, then prepend /work
    PHI_EFFECTS_CONTAINER=()
    for eff in "${PHI_EFFECTS[@]}"; do
        # Strip WORKDIR prefix and prepend /work
        container_path="/work${eff#$WORKDIR}"
        PHI_EFFECTS_CONTAINER+=("$container_path")
    done
    PHI_FILE_STR=$(IFS=';'; echo "${PHI_EFFECTS_CONTAINER[*]}")

    echo "================================================================"
    echo "Running finalization R script..."
    echo "  Phi labels: $PHI_LABEL_STR"
    echo "  Effect files (container paths): $PHI_FILE_STR"
    echo "  Threads: ${num_threads:-8}"
    echo "================================================================"

    set +e
    docker run --rm \
        -v "$WORKDIR:/work" \
        -w /work \
        "$CONTAINER_IMAGE" \
        Rscript prscs_finalize.R \
        "$STATE_PATH" \
        "$SCORE_PATH" \
        "$BETA_PATH" \
        "$DIAG_PATH" \
        "$PHI_LABEL_STR" \
        "$PHI_FILE_STR" \
        "${num_threads:-8}" \
        2>&1 | tee -a "$LOG_PATH"

    FINALIZE_EXIT_CODE=$?
    set -e

    if [ $FINALIZE_EXIT_CODE -ne 0 ]; then
        echo "ERROR: Finalization R script failed with exit code $FINALIZE_EXIT_CODE"
        echo "Last 100 lines of log:"
        tail -100 "$LOG_PATH"
        exit 1
    fi

    echo "Finalization completed successfully"
    echo "Output files:"
    ls -lh "$SCORE_PATH" "$BETA_PATH" "$DIAG_PATH" 2>&1 || echo "ERROR: Expected output files not found"

    rm -f "$STATE_PATH" prscs_finalize.R preflight_prscs.R
    for file in "${PHI_EFFECTS[@]}"; do
        rm -f "$file"
    done
    rm -f "$SUMMARY_PATH"

    mv "$SCORE_PATH" /home/dnanexus/out/score_table/
    mv "$BETA_PATH" /home/dnanexus/out/beta_file/
    mv "$DIAG_PATH" /home/dnanexus/out/diagnostics_file/
    mv "$LOG_PATH" /home/dnanexus/out/log_file/

    dx-upload-all-outputs

    echo ""
    echo "Job 10 completed successfully."
}

main "$@"
