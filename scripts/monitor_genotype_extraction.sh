#!/bin/bash
################################################################################
# Monitor Genotype Extraction Jobs
#
# Monitors running DNAnexus genotype extraction jobs and provides real-time
# status updates and cost tracking.
#
# Usage:
#   # Monitor all running extraction jobs
#   bash scripts/monitor_genotype_extraction.sh
#
#   # Monitor specific submission batch
#   bash scripts/monitor_genotype_extraction.sh genotype_extraction_submission_20250125_143022.csv
#
# Output:
#   - Real-time job status counts
#   - Estimated costs
#   - Failed job details
#   - Completion summary
#
################################################################################

set -e

# Configuration
COST_PER_JOB=0.0042
REFRESH_INTERVAL=30

# Parse arguments
SUBMISSION_LOG=""
if [ $# -gt 0 ]; then
    SUBMISSION_LOG="$1"
    if [ ! -f "$SUBMISSION_LOG" ]; then
        # Try adding results/private/ prefix
        if [ -f "results/private/$SUBMISSION_LOG" ]; then
            SUBMISSION_LOG="results/private/$SUBMISSION_LOG"
        else
            echo "ERROR: Submission log not found: $SUBMISSION_LOG"
            exit 1
        fi
    fi
fi

echo "================================================================"
echo "DNAnexus Genotype Extraction Job Monitor"
echo "================================================================"
echo ""
echo "Monitoring: ${SUBMISSION_LOG:-All extraction jobs}"
echo "Refresh Interval: ${REFRESH_INTERVAL}s"
echo ""

# Function to get job status
get_job_status() {
    local job_id="$1"
    dx describe "$job_id" --json 2>/dev/null | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    print(data.get('state', 'unknown'))
except:
    print('error')
" || echo "error"
}

# Function to parse submission log
get_job_ids_from_log() {
    local log_file="$1"
    if [ -f "$log_file" ]; then
        tail -n +2 "$log_file" | cut -d',' -f4 | grep -v '^$'
    fi
}

# Main monitoring loop
iteration=0
while true; do
    iteration=$((iteration + 1))
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    echo "================================================================"
    echo "Status Update: $timestamp (Iteration $iteration)"
    echo "================================================================"
    echo ""

    # Get job IDs to monitor
    if [ -n "$SUBMISSION_LOG" ]; then
        # Monitor specific submission
        JOB_IDS=$(get_job_ids_from_log "$SUBMISSION_LOG")
    else
        # Monitor all parkukb extraction jobs
        JOB_IDS=$(dx find jobs --name "extract_*" --state running --state runnable --state waiting --brief 2>/dev/null || echo "")
    fi

    if [ -z "$JOB_IDS" ]; then
        echo "No jobs found to monitor."
        if [ $iteration -gt 1 ]; then
            echo ""
            echo "All jobs complete or no active jobs."
            break
        fi
        echo "Waiting for jobs to appear..."
        sleep $REFRESH_INTERVAL
        continue
    fi

    # Count statuses
    declare -A status_counts
    status_counts[done]=0
    status_counts[running]=0
    status_counts[runnable]=0
    status_counts[waiting]=0
    status_counts[failed]=0
    status_counts[error]=0

    total_jobs=0
    failed_jobs=""

    for job_id in $JOB_IDS; do
        total_jobs=$((total_jobs + 1))
        status=$(get_job_status "$job_id")

        # Increment status count
        if [ -n "${status_counts[$status]+x}" ]; then
            status_counts[$status]=$((status_counts[$status] + 1))
        else
            status_counts[$status]=1
        fi

        # Track failed jobs
        if [ "$status" = "failed" ]; then
            job_name=$(dx describe "$job_id" --json 2>/dev/null | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    print(data.get('name', 'unknown'))
except:
    print('unknown')
" || echo "unknown")
            failed_jobs="${failed_jobs}  ${job_id} (${job_name})\n"
        fi
    done

    # Display status summary
    echo "Job Status:"
    echo "  Total Jobs: $total_jobs"
    echo "  Done: ${status_counts[done]}"
    echo "  Running: ${status_counts[running]}"
    echo "  Runnable: ${status_counts[runnable]}"
    echo "  Waiting: ${status_counts[waiting]}"
    echo "  Failed: ${status_counts[failed]}"
    if [ "${status_counts[error]}" -gt 0 ]; then
        echo "  Error (cannot query): ${status_counts[error]}"
    fi
    echo ""

    # Calculate progress
    completed=$((status_counts[done] + status_counts[failed]))
    if [ $total_jobs -gt 0 ]; then
        progress_pct=$(awk "BEGIN {printf \"%.1f\", ($completed / $total_jobs) * 100}")
        echo "Progress: $completed/$total_jobs ($progress_pct%)"
    fi
    echo ""

    # Cost tracking
    completed_cost=$(awk "BEGIN {printf \"%.2f\", ${status_counts[done]} * $COST_PER_JOB}")
    total_cost=$(awk "BEGIN {printf \"%.2f\", $total_jobs * $COST_PER_JOB}")
    echo "Cost:"
    echo "  Completed: £$completed_cost"
    echo "  Estimated Total: £$total_cost"
    echo ""

    # Display failed jobs
    if [ "${status_counts[failed]}" -gt 0 ]; then
        echo "Failed Jobs:"
        echo -e "$failed_jobs"
    fi

    # Check if all complete
    active=$((status_counts[running] + status_counts[runnable] + status_counts[waiting]))
    if [ $active -eq 0 ]; then
        echo "================================================================"
        echo "All Jobs Complete"
        echo "================================================================"
        echo ""
        echo "Final Summary:"
        echo "  Successful: ${status_counts[done]}"
        echo "  Failed: ${status_counts[failed]}"
        echo "  Success Rate: $(awk "BEGIN {printf \"%.1f%%\", (${status_counts[done]} / $total_jobs) * 100}")"
        echo "  Total Cost: £$completed_cost"
        echo ""

        if [ "${status_counts[failed]}" -gt 0 ]; then
            echo "Failed job details:"
            echo -e "$failed_jobs"
            echo "Review failures with: dx describe <job-id>"
        fi

        break
    fi

    # Wait before next iteration
    echo "Refreshing in ${REFRESH_INTERVAL}s... (Ctrl+C to stop)"
    sleep $REFRESH_INTERVAL
    echo ""
done

echo "Monitoring complete."
