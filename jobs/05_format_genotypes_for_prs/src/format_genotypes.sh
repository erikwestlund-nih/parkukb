#!/bin/bash
# Job 05: Format Genotypes for PRS
# Converts BGEN to PLINK binary format with QC filters

set -e -x -o pipefail

main() {
    echo "================================================================"
    echo "Job 05: Format Genotypes for PRS"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "Chromosome: $chromosome"
    echo ""
    echo "QC Thresholds:"
    echo "  MAF: > $maf_threshold"
    echo "  HWE: p > $hwe_threshold"
    echo "  Missingness: < $geno_threshold"
    echo ""

    # Create output directories matching dxapp.json output spec
    mkdir -p /home/dnanexus/out/bed_file
    mkdir -p /home/dnanexus/out/bim_file
    mkdir -p /home/dnanexus/out/fam_file
    mkdir -p /home/dnanexus/out/qc_summary
    mkdir -p /home/dnanexus/out/freq_file
    mkdir -p /home/dnanexus/out/log_file

    # Create working directory
    WORKDIR="/home/dnanexus/work"
    mkdir -p "$WORKDIR"
    cd "$WORKDIR"

    # Download BGEN file
    echo "Downloading BGEN file..."
    dx-download-all-inputs --parallel
    echo ""

    # Find the downloaded BGEN file
    BGEN_FILE=$(find /home/dnanexus/in/bgen_file -name "*.bgen" | head -1)
    if [ -z "$BGEN_FILE" ]; then
        echo "ERROR: No BGEN file found"
        exit 1
    fi

    BGEN_BASENAME=$(basename "$BGEN_FILE" .bgen)
    echo "Processing: $BGEN_BASENAME"
    echo "BGEN file: $BGEN_FILE"
    echo ""

    # Output file prefix
    OUTPUT_PREFIX="${gene}_${cell_type}"

    # Pull analysis container
    CONTAINER_IMAGE="ghcr.io/jhbiostatcenter/parkukb-analysis:2.3"
    echo "Pulling container: $CONTAINER_IMAGE"
    docker pull "$CONTAINER_IMAGE"
    echo ""

    echo "Converting BGEN to PLINK format with QC filters..."
    echo ""

    # Determine sample file path based on chromosome
    if [ "$chromosome" = "X" ]; then
        SAMPLE_PATH="/Bulk/Imputation/UKB imputation from genotype/ukb22828_cX_b0_v3.sample"
    elif [ "$chromosome" = "Y" ]; then
        SAMPLE_PATH="/Bulk/Imputation/UKB imputation from genotype/ukb22828_cXY_b0_v3.sample"
    else
        SAMPLE_PATH="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c${chromosome}_b0_v3.sample"
    fi

    echo "Sample file: $SAMPLE_PATH"

    # Download sample file from project
    # Use DX_PROJECT_CONTEXT_ID to ensure we download from the main project, not job container
    PROJECT_ID="${DX_PROJECT_CONTEXT_ID:-project-Gy94B3jJzG9B3Kx56Q8y60Ff}"
    dx download "${PROJECT_ID}:${SAMPLE_PATH}" -o sample.sample --overwrite

    # Run plink2 in container - conversion with QC
    docker run --rm \
        -v "$WORKDIR:/work" \
        -v "$(dirname $BGEN_FILE):/bgen:ro" \
        -w /work \
        "$CONTAINER_IMAGE" \
        bash -c "
            set -e -x

            # Convert BGEN to PLINK with QC
            # Preserve rsIDs from BGEN; only use chr:pos:ref:alt for missing IDs
            plink2 \
                --bgen /bgen/$(basename $BGEN_FILE) ref-first \
                --sample sample.sample \
                --maf $maf_threshold \
                --hwe $hwe_threshold \
                --geno $geno_threshold \
                --rm-dup exclude-all \
                --set-missing-var-ids @:#:\\\$r:\\\$a \
                --new-id-max-allele-len 1000 \
                --make-bed \
                --out $OUTPUT_PREFIX

            echo \"Variants in output: \$(wc -l < ${OUTPUT_PREFIX}.bim)\"
            echo \"First 5 variant IDs:\"
            head -5 ${OUTPUT_PREFIX}.bim | cut -f2

            # Generate frequency statistics
            plink2 \
                --bfile $OUTPUT_PREFIX \
                --freq \
                --out ${OUTPUT_PREFIX}_freq

            # Generate missingness statistics
            plink2 \
                --bfile $OUTPUT_PREFIX \
                --missing \
                --out ${OUTPUT_PREFIX}_miss

            # Generate HWE statistics
            plink2 \
                --bfile $OUTPUT_PREFIX \
                --hardy \
                --out ${OUTPUT_PREFIX}_hwe
        "

    echo ""
    echo "Conversion complete!"
    echo ""

    # Check outputs exist
    if [ ! -f "${OUTPUT_PREFIX}.bed" ]; then
        echo "ERROR: .bed file not created"
        exit 1
    fi

    if [ ! -f "${OUTPUT_PREFIX}.bim" ]; then
        echo "ERROR: .bim file not created"
        exit 1
    fi

    if [ ! -f "${OUTPUT_PREFIX}.fam" ]; then
        echo "ERROR: .fam file not created"
        exit 1
    fi

    # Get variant counts from plink2 log
    # Plink2 reports: "--bgen: 7705 variants declared in header"
    if [ -f "${OUTPUT_PREFIX}.log" ]; then
        INITIAL_VARIANTS=$(grep -oP '\d+(?= variants declared in header)' "${OUTPUT_PREFIX}.log" || echo "unknown")
    else
        INITIAL_VARIANTS="unknown"
    fi

    # Get post-QC variant count
    POST_QC_VARIANTS=$(wc -l < "${OUTPUT_PREFIX}.bim")
    SAMPLE_COUNT=$(wc -l < "${OUTPUT_PREFIX}.fam")

    # Calculate variants removed
    if [ "$INITIAL_VARIANTS" != "unknown" ]; then
        VARIANTS_REMOVED=$((INITIAL_VARIANTS - POST_QC_VARIANTS))
    else
        VARIANTS_REMOVED="unknown"
    fi

    echo "Initial variants: $INITIAL_VARIANTS"
    echo "Post-QC variants: $POST_QC_VARIANTS"
    echo "Variants removed: $VARIANTS_REMOVED"
    echo "Sample count: $SAMPLE_COUNT"
    echo ""

    # Parse plink2 log to get per-filter removals
    if [ -f "${OUTPUT_PREFIX}.log" ]; then
        MAF_REMOVED=$(grep -oP '\d+(?= variants removed due to minor allele threshold)' "${OUTPUT_PREFIX}.log" || echo "0")
        HWE_REMOVED=$(grep -oP '\d+(?= variants removed due to Hardy-Weinberg)' "${OUTPUT_PREFIX}.log" || echo "0")
        GENO_REMOVED=$(grep -oP '\d+(?= variants removed due to missing genotype)' "${OUTPUT_PREFIX}.log" || echo "0")
    else
        MAF_REMOVED="unknown"
        HWE_REMOVED="unknown"
        GENO_REMOVED="unknown"
    fi

    # Generate QC summary
    QC_FILE="${OUTPUT_PREFIX}_qc_summary.txt"

    cat > "$QC_FILE" <<EOF
Gene: $gene
Cell_Type: $cell_type
Chromosome: $chromosome

QC Thresholds Applied:
  MAF > $maf_threshold
  HWE p-value > $hwe_threshold
  Missingness < $geno_threshold

Variant Counts:
  Initial variants (before QC): $INITIAL_VARIANTS
  Post-QC variants: $POST_QC_VARIANTS
  Total removed: $VARIANTS_REMOVED

Variants Removed by Filter:
  MAF filter: $MAF_REMOVED
  HWE filter: $HWE_REMOVED
  Missingness filter: $GENO_REMOVED

Sample Information:
  Samples: $SAMPLE_COUNT

Output Files:
  BED: ${OUTPUT_PREFIX}.bed
  BIM: ${OUTPUT_PREFIX}.bim
  FAM: ${OUTPUT_PREFIX}.fam

Processing Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF

    # Add frequency summary if available
    if [ -f "${OUTPUT_PREFIX}_freq.afreq" ]; then
        echo "" >> "$QC_FILE"
        echo "MAF Distribution:" >> "$QC_FILE"
        docker run --rm \
            -v "$WORKDIR:/work:ro" \
            -w /work \
            "$CONTAINER_IMAGE" \
            bash -c "
                awk 'NR>1 {print \$5}' ${OUTPUT_PREFIX}_freq.afreq | \
                awk '{
                    if (\$1 < 0.01) rare++
                    else if (\$1 < 0.05) low++
                    else if (\$1 < 0.10) moderate++
                    else common++
                }
                END {
                    print \"  <0.01 (rare): \" rare
                    print \"  0.01-0.05 (low): \" low
                    print \"  0.05-0.10 (moderate): \" moderate
                    print \"  >0.10 (common): \" common
                }'" >> "$QC_FILE"
    fi

    # Add missingness summary if available
    if [ -f "${OUTPUT_PREFIX}_miss.vmiss" ]; then
        echo "" >> "$QC_FILE"
        echo "Missingness Distribution:" >> "$QC_FILE"
        docker run --rm \
            -v "$WORKDIR:/work:ro" \
            -w /work \
            "$CONTAINER_IMAGE" \
            bash -c "
                awk 'NR>1 {print \$5}' ${OUTPUT_PREFIX}_miss.vmiss | \
                awk '{
                    sum += \$1
                    if (\$1 < 0.01) low++
                    else if (\$1 < 0.05) moderate++
                    else high++
                }
                END {
                    mean = (NR > 0) ? sum/NR : 0
                    print \"  Mean: \" mean
                    print \"  <0.01: \" low
                    print \"  0.01-0.05: \" moderate
                    print \"  >0.05: \" high \" (would be filtered)\"
                }'" >> "$QC_FILE"
    fi

    # Add final status
    echo "" >> "$QC_FILE"
    echo "Status: SUCCESS" >> "$QC_FILE"

    echo ""
    echo "QC Summary:"
    cat "$QC_FILE"
    echo ""

    # File size checks
    BED_SIZE=$(stat -c%s "${OUTPUT_PREFIX}.bed" 2>/dev/null || stat -f%z "${OUTPUT_PREFIX}.bed" 2>/dev/null)
    BIM_SIZE=$(stat -c%s "${OUTPUT_PREFIX}.bim" 2>/dev/null || stat -f%z "${OUTPUT_PREFIX}.bim" 2>/dev/null)
    FAM_SIZE=$(stat -c%s "${OUTPUT_PREFIX}.fam" 2>/dev/null || stat -f%z "${OUTPUT_PREFIX}.fam" 2>/dev/null)

    echo "File sizes:"
    echo "  BED: ${BED_SIZE} bytes"
    echo "  BIM: ${BIM_SIZE} bytes"
    echo "  FAM: ${FAM_SIZE} bytes"
    echo ""

    # Warnings for unexpected sizes
    if [ $BED_SIZE -lt 1000 ]; then
        echo "WARNING: BED file suspiciously small (<1 KB)"
        echo "" >> "$QC_FILE"
        echo "WARNING: BED file suspiciously small (<1 KB)" >> "$QC_FILE"
    fi

    if [ $BIM_SIZE -lt 1000 ]; then
        echo "WARNING: BIM file suspiciously small (<1 KB)"
        echo "WARNING: BIM file suspiciously small (<1 KB)" >> "$QC_FILE"
    fi

    if [ $POST_QC_VARIANTS -lt 100 ]; then
        echo "WARNING: Very few variants after QC ($POST_QC_VARIANTS < 100)"
        echo "WARNING: Very few variants after QC ($POST_QC_VARIANTS < 100)" >> "$QC_FILE"
    fi

    # Move outputs to directories matching dxapp.json output spec
    # DNAnexus will find them here and upload them
    mv "${OUTPUT_PREFIX}.bed" /home/dnanexus/out/bed_file/
    mv "${OUTPUT_PREFIX}.bim" /home/dnanexus/out/bim_file/
    mv "${OUTPUT_PREFIX}.fam" /home/dnanexus/out/fam_file/
    mv "$QC_FILE" /home/dnanexus/out/qc_summary/

    # Move frequency file if it exists
    if [ -f "${OUTPUT_PREFIX}_freq.afreq" ]; then
        mv "${OUTPUT_PREFIX}_freq.afreq" /home/dnanexus/out/freq_file/
    fi

    # Move log file if it exists
    if [ -f "${OUTPUT_PREFIX}.log" ]; then
        mv "${OUTPUT_PREFIX}.log" /home/dnanexus/out/log_file/
    fi

    # Upload all outputs to DNAnexus
    # Files will be placed in the --destination directory specified in submission
    echo "Uploading outputs to DNAnexus..."
    dx-upload-all-outputs
    echo ""

    echo ""
    echo "================================================================"
    echo "Formatting complete!"
    echo "================================================================"
    echo ""
    echo "Gene: $gene"
    echo "Cell type: $cell_type"
    echo "Initial variants: $INITIAL_VARIANTS"
    echo "Post-QC variants: $POST_QC_VARIANTS"
    echo "Variants removed: $VARIANTS_REMOVED"
    echo "Samples: $SAMPLE_COUNT"
    echo ""
}
