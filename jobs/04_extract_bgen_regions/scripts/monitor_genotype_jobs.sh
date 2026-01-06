#!/bin/bash
################################################################################
# Monitor Genotype Extraction Jobs
#
# Monitors swiss-army-knife jobs for genotype extraction.
#
# Usage:
#   bash monitor_genotype_jobs.sh [submission_log.csv]
#
# If no log file provided, monitors all jobs with name pattern "extract_chr*"
################################################################################

set -e

# Configuration
UPDATE_INTERVAL=30  # seconds
COST_PER_JOB=0.02

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Get job IDs
get_job_ids() {
    local log_file=$1

    if [ -n "$log_file" ] && [ -f "$log_file" ]; then
        # Extract from submission log
        tail -n +2 "$log_file" | cut -d',' -f3
    else
        # Find all jobs with pattern
        dx find jobs --name "extract_chr*" --brief
    fi
}

# Get job status
get_job_status() {
    local job_id=$1
    dx describe "$job_id" --json | jq -r '.state'
}

# Get job details
get_job_details() {
    local job_id=$1
    dx describe "$job_id" --json
}

# Monitor jobs
monitor_jobs() {
    local log_file=$1

    echo "================================================================"
    echo "Genotype Extraction Job Monitor"
    echo "================================================================"

    if [ -n "$log_file" ]; then
        echo "Monitoring jobs from: $log_file"
    else
        echo "Monitoring all jobs matching: extract_chr*"
    fi

    echo ""

    # Get job IDs
    job_ids=($(get_job_ids "$log_file"))
    n_jobs=${#job_ids[@]}

    if [ $n_jobs -eq 0 ]; then
        echo "No jobs found to monitor"
        exit 0
    fi

    echo "Total jobs: $n_jobs"
    echo ""

    # Monitor loop
    while true; do
        clear
        echo "================================================================"
        echo "Genotype Extraction Job Monitor"
        echo "================================================================"
        echo "Time: $(date)"
        echo "Total jobs: $n_jobs"
        echo ""

        # Count by status
        done_count=0
        running_count=0
        waiting_count=0
        failed_count=0
        other_count=0

        declare -A failed_jobs

        for job_id in "${job_ids[@]}"; do
            status=$(get_job_status "$job_id" 2>/dev/null || echo "unknown")

            case $status in
                done)
                    ((done_count++))
                    ;;
                running)
                    ((running_count++))
                    ;;
                waiting*|runnable)
                    ((waiting_count++))
                    ;;
                failed|terminated)
                    ((failed_count++))
                    failed_jobs[$job_id]=$status
                    ;;
                *)
                    ((other_count++))
                    ;;
            esac
        done

        # Progress summary
        echo "Status Summary:"
        echo -e "  ${GREEN}Done:${NC}    $done_count / $n_jobs ($(( done_count * 100 / n_jobs ))%)"
        echo -e "  ${BLUE}Running:${NC} $running_count"
        echo -e "  ${YELLOW}Waiting:${NC} $waiting_count"

        if [ $failed_count -gt 0 ]; then
            echo -e "  ${RED}Failed:${NC}  $failed_count"
        fi

        if [ $other_count -gt 0 ]; then
            echo "  Other:   $other_count"
        fi

        echo ""

        # Progress bar
        progress=$(( done_count * 50 / n_jobs ))
        printf "Progress: ["
        for ((i=0; i<progress; i++)); do printf "#"; done
        for ((i=progress; i<50; i++)); do printf " "; done
        printf "] %d%%\n" $(( done_count * 100 / n_jobs ))

        echo ""

        # Cost tracking
        jobs_completed=$done_count
        estimated_cost=$(echo "$n_jobs * $COST_PER_JOB" | bc)
        current_cost=$(echo "$jobs_completed * $COST_PER_JOB" | bc)

        echo "Cost Tracking:"
        echo "  Estimated total: £$estimated_cost"
        echo "  Current spend:   £$current_cost"
        echo ""

        # Failed jobs detail
        if [ $failed_count -gt 0 ]; then
            echo -e "${RED}Failed Jobs:${NC}"
            for job_id in "${!failed_jobs[@]}"; do
                job_name=$(dx describe "$job_id" --json | jq -r '.name')
                echo "  $job_id ($job_name) - ${failed_jobs[$job_id]}"
            done
            echo ""
        fi

        # Running jobs detail
        if [ $running_count -gt 0 ]; then
            echo -e "${BLUE}Running Jobs:${NC}"
            for job_id in "${job_ids[@]}"; do
                status=$(get_job_status "$job_id" 2>/dev/null || echo "")
                if [ "$status" = "running" ]; then
                    job_name=$(dx describe "$job_id" --json | jq -r '.name')
                    echo "  $job_id ($job_name)"
                fi
            done | head -5
            if [ $running_count -gt 5 ]; then
                echo "  ... and $(( running_count - 5 )) more"
            fi
            echo ""
        fi

        # Completion check
        if [ $done_count -eq $n_jobs ]; then
            echo -e "${GREEN}All jobs completed!${NC}"
            echo ""
            echo "Summary:"
            echo "  Total jobs: $n_jobs"
            echo "  Successful: $(( done_count - failed_count ))"
            echo "  Failed: $failed_count"
            echo "  Total cost: £$estimated_cost"
            break
        fi

        # Update interval
        echo "Refreshing in $UPDATE_INTERVAL seconds... (Ctrl+C to exit)"
        sleep $UPDATE_INTERVAL
    done
}

# Main
main() {
    local log_file=${1:-""}

    monitor_jobs "$log_file"
}

# Execute
main "$@"
