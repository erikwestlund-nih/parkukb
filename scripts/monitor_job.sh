#!/bin/bash
# Monitor a DNAnexus job
# Usage: ./scripts/monitor_job.sh job-ID

set -e

if [ $# -eq 0 ]; then
    echo "Usage: $0 <job-id>"
    exit 1
fi

JOB_ID="$1"

# Activate Python venv if it exists
if [ -f .venv/bin/activate ]; then
    source .venv/bin/activate
fi

echo "================================================================"
echo "Monitoring job: $JOB_ID"
echo "================================================================"
echo ""

# Show current status
echo "Current status:"
dx describe "$JOB_ID" | grep -E "(State|Created|Started|Stopped|Name|Executable)"
echo ""

# Show recent logs
echo "Recent logs (last 30 lines):"
echo "----------------------------------------------------------------"
dx log "$JOB_ID" 2>&1 | tail -30
echo "----------------------------------------------------------------"
echo ""

# Offer to watch
read -p "Watch job in real-time? (yes/no): " response
if [[ "$response" =~ ^[Yy] ]]; then
    dx watch "$JOB_ID"
fi
