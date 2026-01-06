#!/bin/bash
################################################################################
# Catalog eQTL Files on DNAnexus Platform
#
# This script must be run ON the DNAnexus platform (not locally)
# It catalogs all eQTL files and creates a manifest for Job 03
#
# Usage:
#   dx run --instance-type mem1_ssd1_v2_x2 \
#          --cmd "bash catalog_eqtl_files.sh" \
#          --destination /data/gers/
################################################################################

set -e

echo "================================================================"
echo "eQTL File Catalog for Job 03 Manifest Generation"
echo "================================================================"
date
echo ""

EQTL_DIR="/data/gers/eqtl_filtered"

# Check if directory exists
if ! dx ls $EQTL_DIR &>/dev/null; then
    echo "ERROR: eQTL directory not found: $EQTL_DIR"
    echo "Please verify files were uploaded to this location"
    exit 1
fi

echo "Directory: $EQTL_DIR"
echo ""

# Count total files
echo "Counting files..."
TOTAL=$(dx ls $EQTL_DIR | grep "\.txt$" | wc -l)
echo "Total eQTL files: $TOTAL"
echo ""

# Cell type distribution
echo "Cell type distribution:"
echo "======================"
for cell in Ast Exc Inh Mic Oli OPC End Per VLMC bcell bmem; do
    count=$(dx ls $EQTL_DIR | grep "_${cell}_" | wc -l)
    printf "  %-8s: %3d files\n" "$cell" "$count"
done
echo ""

# Gene count
echo "Unique genes:"
dx ls $EQTL_DIR | grep "\.txt$" | cut -d'_' -f1 | sort -u | wc -l
echo ""

# Sample files
echo "Sample files (first 10):"
echo "======================="
dx ls $EQTL_DIR | grep "\.txt$" | head -10
echo ""

# Create detailed manifest with file IDs
echo "Creating detailed manifest..."
OUTPUT_FILE="eqtl_file_manifest_detailed.csv"

# Header
echo "gene,cell_type,filename,file_id,file_size,created_date" > $OUTPUT_FILE

# Get file details
dx ls $EQTL_DIR | grep "\.txt$" | while read filename; do
    # Parse gene and cell type from filename
    # Format: GENE_CELLTYPE_sumstats.txt
    gene=$(echo "$filename" | cut -d'_' -f1)
    cell=$(echo "$filename" | sed -E 's/.*_([^_]+)_sumstats\.txt/\1/')

    # Get file details
    file_details=$(dx describe "$EQTL_DIR/$filename" --json 2>/dev/null || echo "{}")

    if [ "$file_details" != "{}" ]; then
        file_id=$(echo "$file_details" | jq -r '.id // "UNKNOWN"')
        file_size=$(echo "$file_details" | jq -r '.size // 0')
        created=$(echo "$file_details" | jq -r '.created // 0' | cut -d'T' -f1)

        echo "$gene,$cell,$filename,$file_id,$file_size,$created" >> $OUTPUT_FILE
    fi
done

echo "Saved detailed manifest to: $OUTPUT_FILE"
echo ""

# Count entries
MANIFEST_ENTRIES=$(tail -n +2 $OUTPUT_FILE | wc -l)
echo "Manifest entries: $MANIFEST_ENTRIES"
echo ""

# Inspect sample files to determine format
echo "Inspecting sample files to determine format..."
echo "==============================================="
echo ""

# Sample a brain file
BRAIN_FILE="ABCB1_Ast_sumstats.txt"
echo "Brain eQTL sample: $BRAIN_FILE"
echo "---"
if dx ls "$EQTL_DIR/$BRAIN_FILE" &>/dev/null; then
    echo "Header (first 3 lines):"
    dx cat "$EQTL_DIR/$BRAIN_FILE" | head -3
    echo ""
    echo "Total lines:"
    dx cat "$EQTL_DIR/$BRAIN_FILE" | wc -l
    echo ""
else
    echo "File not found: $BRAIN_FILE"
fi
echo ""

# Sample an immune file
IMMUNE_FILE="ABCB1_bcell_sumstats.txt"
echo "Immune eQTL sample: $IMMUNE_FILE"
echo "---"
if dx ls "$EQTL_DIR/$IMMUNE_FILE" &>/dev/null; then
    echo "Header (first 3 lines):"
    dx cat "$EQTL_DIR/$IMMUNE_FILE" | head -3
    echo ""
    echo "Total lines:"
    dx cat "$EQTL_DIR/$IMMUNE_FILE" | wc -l
    echo ""
else
    echo "File not found: $IMMUNE_FILE"
fi

# Create summary report
echo "Creating summary report..."
SUMMARY_FILE="eqtl_catalog_summary.txt"

cat > $SUMMARY_FILE << EOF
================================================================================
eQTL File Catalog Summary
================================================================================

Date: $(date -u)
Directory: $EQTL_DIR

FILE COUNTS
-----------
Total eQTL files: $TOTAL
Expected combinations: 935 (85 genes × 11 cells)
Coverage: $(echo "scale=1; $TOTAL * 100 / 935" | bc)%

CELL TYPE DISTRIBUTION
----------------------
$(for cell in Ast Exc Inh Mic Oli OPC End Per VLMC bcell bmem; do
    count=$(dx ls $EQTL_DIR | grep "_${cell}_" | wc -l)
    printf "  %-8s: %3d files\n" "$cell" "$count"
done)

FILES CREATED
-------------
1. $OUTPUT_FILE - Detailed manifest with file IDs and metadata
2. $SUMMARY_FILE - This summary report

NEXT STEPS
----------
1. Download $OUTPUT_FILE to local machine
2. Verify genome build from sample file inspection above
3. Run manifest generation script (Job 03)
4. Cross-validate with v1 gene-cell combinations

CRITICAL VERIFICATION
---------------------
[ ] Confirm genome build (hg19 vs hg38) from header inspection
[ ] Document SNP ID format (rsID vs chr:pos)
[ ] Note chromosome format (chr1 vs 1)
[ ] Verify effect size column name (beta vs slope)
[ ] Check for allele columns (ref/alt)

NOTES
-----
$(if [ $TOTAL -lt 935 ]; then
    echo "WARNING: Missing $(( 935 - TOTAL )) expected files"
    echo "This is expected - v1 had 869 successful combinations (93%)"
else
    echo "All expected files present"
fi)

================================================================================
EOF

echo "Saved summary to: $SUMMARY_FILE"
echo ""

# Upload outputs
echo "Uploading outputs..."
dx upload $OUTPUT_FILE --destination /data/gers/ --brief
dx upload $SUMMARY_FILE --destination /data/gers/ --brief
echo "Outputs uploaded to /data/gers/"
echo ""

echo "================================================================"
echo "Catalog Complete"
echo "================================================================"
echo ""
echo "Download the manifest with:"
echo "  dx download /data/gers/$OUTPUT_FILE"
echo ""
echo "Then proceed with local manifest generation (Job 03)"
