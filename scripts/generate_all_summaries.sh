#!/bin/bash
# Generate summaries for all smoke test jobs (05-09)

set -e

echo "================================================================"
echo "Generating Smoke Test Summaries for Jobs 05-09"
echo "================================================================"
echo ""

# Job 05: Format Genotypes
echo "Job 05: Format Genotypes..."
OUTPUT_FILE="outputs/summaries/job05/format_summary.txt"
mkdir -p "$(dirname "$OUTPUT_FILE")"

QC_FILES=$(dx find data --path /test_outputs/formatted_genotypes/ --name "*_qc_summary.txt" --brief 2>/dev/null || echo "")
if [ -n "$QC_FILES" ]; then
    FIRST_QC=$(echo "$QC_FILES" | head -1)
    cat > "$OUTPUT_FILE" << EOF
# Job 05: Format Genotypes - Smoke Test Summary

Date: $(date -u +"%Y-%m-%d")
Test: APOE, AKT2, KEAP1 on chr19

Combinations: $(echo "$QC_FILES" | wc -l)

## Sample Output

$(dx cat "$FIRST_QC" | head -30)
EOF
    echo "  Saved: $OUTPUT_FILE"
else
    echo "  No test data found"
fi

# Job 06: Harmonization
echo "Job 06: eQTL Harmonization..."
OUTPUT_FILE="outputs/summaries/job06/harmonization_summary.txt"
mkdir -p "$(dirname "$OUTPUT_FILE")"

QC_FILES=$(dx find data --path /test_outputs/harmonized_weights/ --name "*_qc_summary.txt" --brief 2>/dev/null || echo "")
if [ -n "$QC_FILES" ]; then
    FIRST_QC=$(echo "$QC_FILES" | head -1)
    cat > "$OUTPUT_FILE" << EOF
# Job 06: eQTL Harmonization - Smoke Test Summary

Date: $(date -u +"%Y-%m-%d")
Test: APOE, AKT2, KEAP1 on chr19

Combinations: $(echo "$QC_FILES" | wc -l)

## Sample Output

$(dx cat "$FIRST_QC" | head -30)
EOF
    echo "  Saved: $OUTPUT_FILE"
else
    echo "  No test data found"
fi

# Job 07: PRSice2
echo "Job 07: PRSice2..."
OUTPUT_FILE="outputs/summaries/job07/prsice2_summary.txt"
mkdir -p "$(dirname "$OUTPUT_FILE")"

SCORE_FILES=$(dx find data --path /test_outputs/prsice2_scores/ --name "*APOE*Ast*" --brief 2>/dev/null | head -1 || echo "")
if [ -n "$SCORE_FILES" ]; then
    cat > "$OUTPUT_FILE" << EOF
# Job 07: PRSice2 - Smoke Test Summary

Date: $(date -u +"%Y-%m-%d")
Test: APOE, AKT2, KEAP1 on chr19

Files found: $(dx find data --path /test_outputs/prsice2_scores/ --brief | wc -l)

Status: Test outputs available

## Output Structure

$(dx ls /test_outputs/prsice2_scores/ | head -10)
EOF
    echo "  Saved: $OUTPUT_FILE"
else
    echo "  No test data found"
fi

# Job 08: LDpred2
echo "Job 08: LDpred2..."
OUTPUT_FILE="outputs/summaries/job08/ldpred2_summary.txt"
mkdir -p "$(dirname "$OUTPUT_FILE")"

DIAG_FILES=$(dx find data --path /test_outputs/ldpred2_scores/ --name "*diagnostics*" --brief 2>/dev/null | head -1 || echo "")
if [ -n "$DIAG_FILES" ]; then
    cat > "$OUTPUT_FILE" << EOF
# Job 08: LDpred2 - Smoke Test Summary

Date: $(date -u +"%Y-%m-%d")
Test: APOE, AKT2, KEAP1 on chr19
Status: SUCCESSFUL (Jobs completed)

Files found: $(dx find data --path /test_outputs/ldpred2_scores/ --brief | wc -l)

## Sample Diagnostics

$(dx cat "$DIAG_FILES")
EOF
    echo "  Saved: $OUTPUT_FILE"
else
    echo "  No test data found"
fi

# Job 09: Lassosum
echo "Job 09: Lassosum..."
OUTPUT_FILE="outputs/summaries/job09/lassosum_summary.txt"
mkdir -p "$(dirname "$OUTPUT_FILE")"

DIAG_FILES=$(dx find data --path /test_outputs/lassosum_scores/ --name "*diagnostics*" --brief 2>/dev/null | head -1 || echo "")
if [ -n "$DIAG_FILES" ]; then
    cat > "$OUTPUT_FILE" << EOF
# Job 09: Lassosum - Smoke Test Summary

Date: $(date -u +"%Y-%m-%d")
Test: APOE, AKT2, KEAP1 on chr19
Status: SUCCESSFUL (Jobs completed)

Files found: $(dx find data --path /test_outputs/lassosum_scores/ --brief | wc -l)

## Sample Diagnostics

$(dx cat "$DIAG_FILES")
EOF
    echo "  Saved: $OUTPUT_FILE"
else
    echo "  No test data found"
fi

echo ""
echo "================================================================"
echo "Summary Generation Complete"
echo "================================================================"
echo ""
echo "Summaries saved to outputs/summaries/job{05-09}/"
ls -lh outputs/summaries/job*/
