#!/bin/bash
################################################################################
# ParkUKB v2 Genotype Extraction and Formatting
#
# This script executes on DNAnexus workers to extract and format genotypes
# for all gene-cell combinations on a specified chromosome.
################################################################################

set -e -x -o pipefail

main() {
    echo "================================================================"
    echo "ParkUKB v2 Genotype Extraction - Chromosome $chromosome"
    echo "================================================================"

    # Download UKBB BGEN files using dxfuse
    echo "Mounting UK Biobank genotype data..."

    # Format chromosome for UKBB file naming (1 -> 01, X -> 0X)
    if [ "$chromosome" == "X" ]; then
        CHR_FORMATTED="0X"
    elif [ "$chromosome" == "Y" ]; then
        CHR_FORMATTED="0Y"
    elif [ "$chromosome" == "MT" ]; then
        CHR_FORMATTED="MT"
    else
        CHR_FORMATTED=$(printf "%02d" "$chromosome")
    fi

    echo "  Downloading BGEN file for chromosome $chromosome..."
    dx download "/Bulk/Imputation/UKB imputation from genotype/ukb22828_c${CHR_FORMATTED}_b0_v3.bgen" -o ukb22828_c${CHR_FORMATTED}_b0_v3.bgen
    dx download "/Bulk/Imputation/UKB imputation from genotype/ukb22828_c${CHR_FORMATTED}_b0_v3.bgen.bgi" -o ukb22828_c${CHR_FORMATTED}_b0_v3.bgen.bgi

    # Install plink2 (can read BGEN files directly)
    echo "  Installing plink2..."
    wget -q -O /tmp/plink2.zip https://github.com/chrchang/plink-ng/releases/download/v2.00a6LM/plink2_linux_avx2_20250105.zip
    unzip -q /tmp/plink2.zip -d /tmp
    cp /tmp/plink2 /usr/local/bin/
    chmod +x /usr/local/bin/plink2

    echo "Setup complete"
    echo ""

    # Download manifest file
    echo "Downloading manifest..."
    dx download "$manifest" -o manifest.csv

    # Generate extraction script (R script is at /build_extraction_commands.R from resources/)
    echo "Generating extraction commands..."
    Rscript /build_extraction_commands.R manifest.csv "$chromosome" > extraction_script.sh

    # Make script executable
    chmod +x extraction_script.sh

    # Execute extraction
    echo "Executing extraction..."
    bash extraction_script.sh

    # Upload QC summary
    echo "Uploading QC summary..."
    extraction_summary=$(dx upload qc/extraction_summary.txt --brief)
    dx-jobutil-add-output extraction_summary "$extraction_summary" --class=file

    # Upload per-combination QC files
    echo "Uploading per-combination QC files..."
    for qc_file in qc/*_qc.txt; do
        if [ -f "$qc_file" ]; then
            qc_id=$(dx upload "$qc_file" --brief)
            dx-jobutil-add-output qc_files "$qc_id" --class=array:file
        fi
    done

    # Upload PRSice2 files
    echo "Uploading PRSice2 format files..."
    for file in formatted/prsice2/*.{bgen,sample}; do
        if [ -f "$file" ]; then
            file_id=$(dx upload "$file" --brief)
            dx-jobutil-add-output prsice2_files "$file_id" --class=array:file
        fi
    done

    # Upload PLINK files
    echo "Uploading PLINK format files..."
    for file in formatted/plink/*.{bed,bim,fam}; do
        if [ -f "$file" ]; then
            file_id=$(dx upload "$file" --brief)
            dx-jobutil-add-output plink_files "$file_id" --class=array:file
        fi
    done

    # Upload LDpred2 files
    echo "Uploading LDpred2 variant files..."
    for file in formatted/ldpred2/*_variants.txt; do
        if [ -f "$file" ]; then
            file_id=$(dx upload "$file" --brief)
            dx-jobutil-add-output ldpred2_files "$file_id" --class=array:file
        fi
    done

    # Upload weight templates
    echo "Uploading weight templates..."
    for file in weights/*_weights_template.txt; do
        if [ -f "$file" ]; then
            file_id=$(dx upload "$file" --brief)
            dx-jobutil-add-output weight_templates "$file_id" --class=array:file
        fi
    done

    echo "================================================================"
    echo "Extraction complete!"
    echo "================================================================"
}
