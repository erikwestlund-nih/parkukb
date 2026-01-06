#!/bin/bash
################################################################################
# Wrapper script to submit genotype extraction test (chr19)
################################################################################

set -e

cd /Users/erikwestlund/code/parkukb_v2

# Run the R submission script for chr19 test
Rscript jobs/04_extract_bgen_regions/scripts/submit_bgen_extraction.R \
  --chromosome 19 \
  --test \
  --dry-run

echo ""
echo "Dry run complete. Remove --dry-run to submit jobs."
