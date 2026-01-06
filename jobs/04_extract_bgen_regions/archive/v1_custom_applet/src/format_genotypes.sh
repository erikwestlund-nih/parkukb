#!/bin/bash
################################################################################
# Format Genotypes for PRS Methods
#
# Converts extracted BGEN files to formats required by PRS methods.
# Called by build_extraction_commands.R for each gene-cell combination.
#
# Usage:
#   bash format_genotypes.sh <bgen_file> <combination> <chr> <manifest_row>
#
# Requires: plink2, qctool, bgenix (available in swiss-army-knife)
################################################################################

set -e -o pipefail

# Arguments
BGEN_FILE=$1
COMBINATION=$2
CHR=$3
MANIFEST_DATA=$4  # Pipe-delimited: gene|cell|beta|se|pval|rsid|pos|ref|alt

if [ -z "$BGEN_FILE" ] || [ ! -f "$BGEN_FILE" ]; then
    echo "ERROR: BGEN file not found: $BGEN_FILE"
    exit 1
fi

echo "Formatting $COMBINATION..."

# Create output directories
mkdir -p formatted/prsice2
mkdir -p formatted/ldpred2
mkdir -p formatted/plink
mkdir -p weights
mkdir -p qc

# Extract base name
BASENAME=$(basename "$BGEN_FILE" .bgen)

# ============================================================================
# 1. Generate .sample file (required for PRSice2 and conversions)
# ============================================================================
echo "  Generating .sample file..."

# Use qctool to create sample file from BGEN
qctool -g "$BGEN_FILE" -os "formatted/prsice2/${BASENAME}.sample" 2>/dev/null || {
    # Fallback: create minimal sample file
    echo -e "ID_1 ID_2 missing\n0 0 0" > "formatted/prsice2/${BASENAME}.sample"
    echo "    Warning: Created minimal sample file (qctool failed)"
}

# ============================================================================
# 2. PRSice2 format (BGEN + .sample)
# ============================================================================
echo "  Preparing PRSice2 format..."
cp "$BGEN_FILE" "formatted/prsice2/${BASENAME}.bgen"
# Sample file already created above

# ============================================================================
# 3. PLINK format (for Lassosum and PRS-CS)
# ============================================================================
echo "  Converting to PLINK format..."

plink2 \
    --bgen "$BGEN_FILE" ref-first \
    --sample "formatted/prsice2/${BASENAME}.sample" \
    --make-bed \
    --out "formatted/plink/${BASENAME}" \
    --output-chr chrM \
    --set-all-var-ids @:#:\$r:\$a \
    --new-id-max-allele-len 1000 \
    --threads 1 \
    --memory 4000 \
    2>&1 | grep -v "Warning" || true

if [ ! -f "formatted/plink/${BASENAME}.bed" ]; then
    echo "    ERROR: PLINK conversion failed"
    exit 1
fi

# ============================================================================
# 4. Extract variant information for allele harmonization
# ============================================================================
echo "  Extracting variant information..."

# Get SNP info from PLINK .bim file
# Format: chr, rsid, cm, pos, a1, a2
awk '{print $1":"$4":"$6":"$5"\t"$2"\t"$5"\t"$6}' \
    "formatted/plink/${BASENAME}.bim" \
    > "qc/${BASENAME}_snp_info.txt"

SNP_COUNT=$(wc -l < "qc/${BASENAME}_snp_info.txt")
echo "    Extracted $SNP_COUNT SNPs"

# ============================================================================
# 5. LDpred2 format (R-readable variant list)
# ============================================================================
echo "  Creating LDpred2 format..."

# Create tab-delimited file with SNP information
echo -e "snp_id\trsid\ta1\ta2" > "formatted/ldpred2/${BASENAME}_variants.txt"
cat "qc/${BASENAME}_snp_info.txt" >> "formatted/ldpred2/${BASENAME}_variants.txt"

# ============================================================================
# 6. Generate weight file with allele harmonization
# ============================================================================
echo "  Generating weight file..."

# Parse manifest data (pipe-delimited)
# Format: gene|cell|beta|se|pval|rsid|pos|ref|alt
IFS='|' read -r GENE CELL BETA SE PVAL RSID POS REF ALT <<< "$MANIFEST_DATA"

# Create weight file header
echo -e "snp_id\trsid\teffect_allele\tother_allele\tbeta\tse\tpval" \
    > "weights/${BASENAME}_weights.txt"

# For now, create single-SNP weight file as placeholder
# In production, this would harmonize with eQTL data
echo -e "${CHR}:${POS}:${REF}:${ALT}\t${RSID}\t${REF}\t${ALT}\t${BETA}\t${SE}\t${PVAL}" \
    >> "weights/${BASENAME}_weights.txt"

echo "    Weight file created (placeholder with eQTL lead SNP)"

# ============================================================================
# 7. QC metrics
# ============================================================================
echo "  Computing QC metrics..."

# Basic file size check
BGEN_SIZE=$(du -h "$BGEN_FILE" | cut -f1)
BED_SIZE=$(du -h "formatted/plink/${BASENAME}.bed" | cut -f1)

# SNP count validation
if [ "$SNP_COUNT" -lt 10 ]; then
    echo "    WARNING: Low SNP count ($SNP_COUNT < 10)"
fi

if [ "$SNP_COUNT" -gt 100000 ]; then
    echo "    WARNING: High SNP count ($SNP_COUNT > 100,000)"
fi

# Create QC summary
cat > "qc/${BASENAME}_qc.txt" <<EOF
Gene-Cell Combination QC Summary
================================
Combination: $COMBINATION
Gene: $GENE
Cell Type: $CELL
Chromosome: $CHR

File Sizes:
-----------
BGEN: $BGEN_SIZE
PLINK BED: $BED_SIZE

SNP Metrics:
------------
Total SNPs: $SNP_COUNT
Lead SNP: $RSID (${CHR}:${POS})
eQTL Beta: $BETA
eQTL SE: $SE
eQTL P-value: $PVAL

Output Files:
-------------
PRSice2: formatted/prsice2/${BASENAME}.bgen
PRSice2: formatted/prsice2/${BASENAME}.sample
PLINK: formatted/plink/${BASENAME}.{bed,bim,fam}
LDpred2: formatted/ldpred2/${BASENAME}_variants.txt
Weights: weights/${BASENAME}_weights.txt

Status: COMPLETE
EOF

echo "  Formatting complete for $COMBINATION"
echo ""
