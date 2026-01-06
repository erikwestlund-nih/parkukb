#!/bin/bash

# Monitor BGEN extraction jobs
# Job 04: Extract BGEN Regions
#
# This script monitors the status of swiss-army-knife extraction jobs
# and provides a summary of completed, running, and failed jobs.
#
# Usage:
#   ./monitor_extraction.sh bgen_extraction_submission_20251027_123456.csv
#   ./monitor_extraction.sh  # Auto-detects most recent submission log

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Find submission log
if [ -z "$1" ]; then
  LOG_FILE=$(ls -t bgen_extraction_submission_*.csv 2>/dev/null | head -1)
  if [ -z "$LOG_FILE" ]; then
    echo -e "${RED}Error: No submission log found${NC}"
    echo "Usage: $0 [submission_log.csv]"
    exit 1
  fi
  echo -e "${BLUE}Using most recent log: $LOG_FILE${NC}"
else
  LOG_FILE="$1"
fi

if [ ! -f "$LOG_FILE" ]; then
  echo -e "${RED}Error: Log file not found: $LOG_FILE${NC}"
  exit 1
fi

# Count total jobs
TOTAL=$(tail -n +2 "$LOG_FILE" | wc -l | tr -d ' ')
echo -e "${BLUE}Total jobs: $TOTAL${NC}"

# Track status counts
DONE=0
RUNNING=0
FAILED=0
WAITING=0

# Create temporary status file
STATUS_FILE=$(mktemp)

echo -e "\n${BLUE}Checking job status...${NC}\n"

# Process each job
tail -n +2 "$LOG_FILE" | while IFS=, read -r combination chromosome job_id status submitted_at; do
  # Remove quotes
  job_id=$(echo "$job_id" | tr -d '"')
  combination=$(echo "$combination" | tr -d '"')

  if [ "$job_id" == "FAILED" ]; then
    echo -e "${RED}FAILED${NC} - $combination (submission failed)"
    echo "FAILED" >> "$STATUS_FILE"
    continue
  fi

  # Get job status
  JOB_STATUS=$(dx describe "$job_id" --json 2>/dev/null | jq -r '.state' || echo "unknown")

  case "$JOB_STATUS" in
    done)
      echo -e "${GREEN}DONE${NC}    - $combination ($job_id)"
      echo "DONE" >> "$STATUS_FILE"
      ;;
    running)
      echo -e "${YELLOW}RUNNING${NC} - $combination ($job_id)"
      echo "RUNNING" >> "$STATUS_FILE"
      ;;
    failed)
      echo -e "${RED}FAILED${NC}  - $combination ($job_id)"
      echo "FAILED" >> "$STATUS_FILE"
      ;;
    waiting*|runnable)
      echo -e "${BLUE}WAITING${NC} - $combination ($job_id)"
      echo "WAITING" >> "$STATUS_FILE"
      ;;
    *)
      echo -e "${YELLOW}UNKNOWN${NC} - $combination ($job_id) [status: $JOB_STATUS]"
      echo "UNKNOWN" >> "$STATUS_FILE"
      ;;
  esac
done

# Summary
echo -e "\n${BLUE}===============================================${NC}"
echo -e "${BLUE}SUMMARY${NC}"
echo -e "${BLUE}===============================================${NC}"

if [ -f "$STATUS_FILE" ]; then
  DONE=$(grep -c "^DONE$" "$STATUS_FILE" 2>/dev/null || echo 0)
  RUNNING=$(grep -c "^RUNNING$" "$STATUS_FILE" 2>/dev/null || echo 0)
  FAILED=$(grep -c "^FAILED$" "$STATUS_FILE" 2>/dev/null || echo 0)
  WAITING=$(grep -c "^WAITING$" "$STATUS_FILE" 2>/dev/null || echo 0)
  UNKNOWN=$(grep -c "^UNKNOWN$" "$STATUS_FILE" 2>/dev/null || echo 0)

  echo -e "${GREEN}Done:    $DONE${NC}"
  echo -e "${YELLOW}Running: $RUNNING${NC}"
  echo -e "${BLUE}Waiting: $WAITING${NC}"
  echo -e "${RED}Failed:  $FAILED${NC}"

  if [ "$UNKNOWN" -gt 0 ]; then
    echo -e "${YELLOW}Unknown: $UNKNOWN${NC}"
  fi

  # Progress percentage
  if [ "$TOTAL" -gt 0 ]; then
    COMPLETE_PCT=$((DONE * 100 / TOTAL))
    echo -e "\n${BLUE}Progress: $COMPLETE_PCT% ($DONE/$TOTAL)${NC}"
  fi

  # Clean up
  rm "$STATUS_FILE"
fi

echo -e "${BLUE}===============================================${NC}"

# Check if all done
if [ "$DONE" -eq "$TOTAL" ]; then
  echo -e "\n${GREEN}All jobs completed successfully!${NC}"
  exit 0
elif [ "$FAILED" -gt 0 ]; then
  echo -e "\n${RED}WARNING: $FAILED jobs failed${NC}"
  exit 1
else
  echo -e "\n${YELLOW}Jobs still in progress. Run this script again to check status.${NC}"
  exit 0
fi
