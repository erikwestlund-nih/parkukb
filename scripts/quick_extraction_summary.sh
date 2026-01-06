#!/bin/bash
# Quick extraction summary aggregation

set -e

OUTPUT_DIR="results/public/job04"
mkdir -p "$OUTPUT_DIR"

echo "Downloading extraction QC files..."
dx find data --path /outputs/extracted_genotypes/ --name "*_qc.txt" --brief | \
  head -50 | \
  while read file_id; do
    filename=$(dx describe "$file_id" --name)
    dx cat "$file_id" >> "$OUTPUT_DIR/all_qc_raw.txt"
    echo "---" >> "$OUTPUT_DIR/all_qc_raw.txt"
  done

echo "Creating summary..."
cat > "$OUTPUT_DIR/extraction_summary.txt" << 'EOF'
# Genotype Extraction Summary

Downloaded from: /outputs/extracted_genotypes/
Date: $(date)

First 50 gene-cell combinations extraction QC reports aggregated.

See all_qc_raw.txt for raw concatenated QC files.
EOF

wc -l "$OUTPUT_DIR/all_qc_raw.txt"
echo "Done. Files in $OUTPUT_DIR/"
