#!/bin/bash
################################################################################
# Validate Genotype Extraction Jobs
#
# This script validates completed genotype extraction jobs by downloading
# outputs and comparing against reference bgenix extractions.
#
# Usage:
#   bash validate_genotype_extraction.sh <job_id> [<job_id2> ...]
#   bash validate_genotype_extraction.sh --all    # Validate all completed jobs
#
# Requirements:
#   - dx CLI configured and authenticated
#   - bgenix available on PATH
#
################################################################################

set -e -o pipefail

# Determine script directory for relative path resolution
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VALIDATOR_SCRIPT="$PROJECT_ROOT/jobs/04_rebuild_target_snp_extraction/src/validate_extraction.sh"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "================================================================"
echo "Genotype Extraction Validation"
echo "================================================================"
echo ""

# Check for arguments
if [ $# -eq 0 ]; then
    echo "ERROR: No job IDs provided"
    echo ""
    echo "Usage:"
    echo "  $0 <job_id> [<job_id2> ...]"
    echo "  $0 --all    # Validate all completed extraction jobs"
    exit 1
fi

# Handle --all flag
if [ "$1" = "--all" ]; then
    echo "Finding all completed genotype extraction jobs..."
    JOB_IDS=$(dx find jobs --name "parkukb_extract_target_genotypes*" --state done --brief)

    if [ -z "$JOB_IDS" ]; then
        echo "No completed jobs found"
        exit 0
    fi

    echo "Found $(echo "$JOB_IDS" | wc -l) completed jobs"
    echo ""
else
    JOB_IDS="$@"
fi

# Create temporary working directory
WORK_DIR=$(mktemp -d)
trap "rm -rf $WORK_DIR" EXIT

cd "$WORK_DIR"

# Summary counters
TOTAL_JOBS=0
PASSED_JOBS=0
FAILED_JOBS=0

# Validate each job
for JOB_ID in $JOB_IDS; do
    TOTAL_JOBS=$((TOTAL_JOBS + 1))

    echo "================================================================"
    echo "Validating job: $JOB_ID"
    echo "================================================================"
    echo ""

    # Get job details
    JOB_INFO=$(dx describe "$JOB_ID" --json)
    COMBINATION=$(echo "$JOB_INFO" | jq -r '.input.gene_cell_combination')
    STATE=$(echo "$JOB_INFO" | jq -r '.state')

    echo "Combination: $COMBINATION"
    echo "State: $STATE"
    echo ""

    # Skip if job not done
    if [ "$STATE" != "done" ]; then
        echo -e "${YELLOW}SKIP: Job not in 'done' state${NC}"
        echo ""
        continue
    fi

    # Get output file IDs
    BGEN_ID=$(echo "$JOB_INFO" | jq -r '.output.genotypes_bgen."$dnanexus_link"')
    MANIFEST_ID=$(echo "$JOB_INFO" | jq -r '.input.manifest."$dnanexus_link"')

    if [ -z "$BGEN_ID" ] || [ "$BGEN_ID" = "null" ]; then
        echo -e "${RED}FAIL: No genotypes_bgen output found${NC}"
        FAILED_JOBS=$((FAILED_JOBS + 1))
        echo ""
        continue
    fi

    # Download files
    echo "Downloading outputs..."
    dx download "$BGEN_ID" -o genotypes.bgen
    dx download "$MANIFEST_ID" -o manifest.csv
    echo ""

    # Run validation script (use dynamically resolved path)
    if bash "$VALIDATOR_SCRIPT" genotypes.bgen manifest.csv "$COMBINATION"; then
        echo -e "${GREEN}PASS: Validation successful${NC}"
        PASSED_JOBS=$((PASSED_JOBS + 1))
    else
        echo -e "${RED}FAIL: Validation failed${NC}"
        FAILED_JOBS=$((FAILED_JOBS + 1))
    fi

    # Clean up files for next iteration
    rm -f genotypes.bgen manifest.csv extracted_variants.txt reference_variants.txt validation_report.txt

    echo ""
done

# Print summary
echo "================================================================"
echo "Validation Summary"
echo "================================================================"
echo ""
echo "Total jobs validated: $TOTAL_JOBS"
echo -e "${GREEN}Passed: $PASSED_JOBS${NC}"
echo -e "${RED}Failed: $FAILED_JOBS${NC}"
echo ""

if [ "$FAILED_JOBS" -eq 0 ]; then
    echo -e "${GREEN}All validations passed!${NC}"
    exit 0
else
    echo -e "${YELLOW}Some validations failed. See details above.${NC}"
    exit 1
fi
