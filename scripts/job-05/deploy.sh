#!/bin/bash
# Job 05: Deploy Format Genotypes Applet to DNAnexus
#
# Builds the applet on the DNAnexus platform
# No cost for build, only for runs

set -e

echo "================================================================"
echo "Job 05: Deploy Format Genotypes Applet"
echo "================================================================"
echo ""

# Check venv
if [[ -z "$VIRTUAL_ENV" ]]; then
  echo "ERROR: Virtual environment not activated"
  echo "Please run: source .venv/bin/activate"
  exit 1
fi

# Check dx
if ! command -v dx &> /dev/null; then
  echo "ERROR: dx command not found"
  exit 1
fi

# Check logged in
if ! dx whoami &> /dev/null; then
  echo "ERROR: Not logged in to DNAnexus"
  echo "Please run: dx login"
  exit 1
fi

echo "Logged in as: $(dx whoami)"
echo ""

# Go to project root
cd "$(dirname "$0")/../.."

# Navigate to job directory
JOB_DIR="jobs/05_format_genotypes_for_prs"
cd "$JOB_DIR"

# Parse version from dxapp.json
VERSION=$(grep '"version":' dxapp.json | sed 's/.*"version": "\(.*\)".*/\1/')
echo "Building version: $VERSION"
echo ""

# Build destination
DESTINATION="/jobs/parkukb_v2_format_genotypes"

# Build the applet
echo "Building applet on DNAnexus..."
echo ""

dx build -f --destination "$DESTINATION"

if [ $? -eq 0 ]; then
  echo ""
  echo "================================================================"
  echo "Build successful!"
  echo "================================================================"
  echo ""
  echo "Applet location: $DESTINATION"
  echo "Version: $VERSION"
  echo ""
  echo "Next steps:"
  echo ""
  echo "  1. Verify build:"
  echo "     dx describe $DESTINATION"
  echo ""
  echo "  2. Run single-format test:"
  echo "     ./scripts/job-05/run_single_job.sh"
  echo ""
  echo "  3. Run chr19 test:"
  echo "     ./scripts/job-05/run_all_jobs.sh --chromosome 19 --test"
  echo ""
  echo "  4. Run production formatting:"
  echo "     ./scripts/job-05/run_all_jobs.sh --chromosome all"
  echo ""
else
  echo ""
  echo "================================================================"
  echo "Build failed!"
  echo "================================================================"
  echo ""
  echo "Check the error messages above."
  exit 1
fi
