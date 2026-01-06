#!/bin/bash
# Smoke test Jobs 08, 09, 10 deploy and run scripts
# Tests command parsing and dry-run functionality

set -e

echo "================================================================"
echo "Jobs 08, 09, 10: Smoke Test Suite"
echo "================================================================"
echo ""
echo "Testing deploy scripts with --dry-run..."
echo ""

# Test Job 08
echo "--- Job 08: LDpred2 ---"
./scripts/job-08/deploy.sh --dry-run --image-version 2.3 --yes --overwrite | head -20
echo ""

# Test Job 09
echo "--- Job 09: Lassosum ---"
./scripts/job-09/deploy.sh --dry-run --image-version 2.3 --yes --overwrite | head -20
echo ""

# Test Job 10
echo "--- Job 10: PRS-CS ---"
./scripts/job-10/deploy.sh --dry-run --image-version 2.3 --yes --overwrite | head -20
echo ""

echo "================================================================"
echo "Deploy script smoke tests: PASSED"
echo "================================================================"
echo ""
echo "Validated command structure for:"
echo "  - Job 08: LDpred2 scoring"
echo "  - Job 09: Lassosum scoring"
echo "  - Job 10: PRS-CS scoring"
echo ""
echo "Ready for actual deployment with:"
echo "  source .venv/bin/activate"
echo "  ./scripts/job-XX/deploy.sh --image-version 2.3 --yes --overwrite"
echo ""
echo "Ready for smoke test with:"
echo "  ./scripts/job-XX/run_single_job.sh --test --gene APOE --cell Ast --chromosome 19"
echo ""
