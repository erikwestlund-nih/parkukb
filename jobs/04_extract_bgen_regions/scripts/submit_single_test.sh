#!/bin/bash
# Quick single-job test for Job 04
# Tests APOE_Ast extraction with full QC pipeline

set -e

cd /Users/erikwestlund/code/parkukb_v2

echo "================================================================"
echo "Job 04: Single Extraction Test"
echo "================================================================"
echo ""
echo "Testing: APOE_Ast (Astrocyte)"
echo "Chromosome: 19"
echo ""

# Extract just APOE_Ast row from manifest
MANIFEST="data/final/public/gene_cell_manifest_v1.0.csv"
TEMP_MANIFEST=$(mktemp)

# Get header + APOE_Ast row
head -n 1 "$MANIFEST" > "$TEMP_MANIFEST"
grep "APOE,Ast" "$MANIFEST" >> "$TEMP_MANIFEST"

echo "Temporary manifest created with 1 combination"
echo ""

# Submit using modified manifest
Rscript jobs/04_extract_bgen_regions/scripts/submit_bgen_extraction.R \
  --chromosome 19 \
  --manifest "$TEMP_MANIFEST" \
  --destination /outputs/extracted_genotypes

echo ""
echo "================================================================"
echo "Job submitted!"
echo "================================================================"
echo ""
echo "Next steps:"
echo ""
echo "1. Check job status:"
echo "   dx find jobs --name 'extract_APOE_Ast' --created-after=-1h"
echo ""
echo "2. Watch job progress:"
echo "   dx watch job-XXXXX"
echo ""
echo "3. After completion, check outputs:"
echo "   dx ls /outputs/extracted_genotypes/chr19/"
echo "   dx ls /outputs/extracted_genotypes/chr19/qc/"
echo ""
echo "4. View QC file:"
echo "   dx cat /outputs/extracted_genotypes/chr19/qc/APOE_Ast_extraction_qc.txt"
echo ""
echo "5. If successful, run full chr19 test (33 combinations):"
echo "   Rscript jobs/04_extract_bgen_regions/scripts/submit_bgen_extraction.R --chromosome 19 --test"
echo ""

# Cleanup
rm "$TEMP_MANIFEST"
