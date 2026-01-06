#!/bin/bash
# Generate Job 05 (Format Genotypes) summary from test outputs

set -e

OUTPUT_FILE="results/public/job05/format_summary.txt"
mkdir -p "$(dirname "$OUTPUT_FILE")"

echo "Collecting Job 05 test outputs..."

# Find QC summary files from test runs
QC_FILES=$(dx find data --path /test_outputs/formatted_genotypes/ --name "*_qc_summary.txt" --brief)

if [ -z "$QC_FILES" ]; then
    echo "No QC files found in /test_outputs/formatted_genotypes/"
    exit 1
fi

# Download and aggregate
TEMP_DIR=$(mktemp -d)
COUNT=0

echo "$QC_FILES" | while read file_id; do
    filename=$(dx describe "$file_id" --name)
    dx cat "$file_id" > "$TEMP_DIR/$filename"
    COUNT=$((COUNT + 1))
done

# Create summary
cat > "$OUTPUT_FILE" << EOF
# Job 05: Format Genotypes - Test Summary

Date: $(date -u +"%Y-%m-%d")
Test Mode: APOE, AKT2, KEAP1 on chr19

## Overview

Test combinations processed: $(echo "$QC_FILES" | wc -l)
Location: /test_outputs/formatted_genotypes/

## Sample QC

EOF

# Add first QC file as example
FIRST_QC=$(echo "$QC_FILES" | head -1)
if [ -n "$FIRST_QC" ]; then
    echo "### Example: $(dx describe "$FIRST_QC" --name | sed 's/_qc_summary.txt//')" >> "$OUTPUT_FILE"
    echo '```' >> "$OUTPUT_FILE"
    dx cat "$FIRST_QC" >> "$OUTPUT_FILE"
    echo '```' >> "$OUTPUT_FILE"
fi

rm -rf "$TEMP_DIR"

echo "Summary saved to: $OUTPUT_FILE"
cat "$OUTPUT_FILE"
