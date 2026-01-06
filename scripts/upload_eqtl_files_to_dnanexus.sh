#!/bin/bash
################################################################################
# Upload Processed eQTL Files to DNAnexus with Hash Verification
#
# This script uploads the processed eQTL files (with hg19 coordinates) to
# DNAnexus and verifies MD5 hashes after upload to ensure data integrity.
#
# Prerequisites:
#   - dx CLI authenticated (dx login)
#   - Processing manifest at data/source/public/eqtl_processed/processing_manifest.csv
#   - All eQTL files present in data/source/public/eqtl_processed/
#
# Usage:
#   ./scripts/upload_eqtl_files_to_dnanexus.sh [--destination /path/on/platform] [--dry-run]
#
# Options:
#   --destination PATH    Destination path on DNAnexus (default: /inputs/eqtl_data_hg19/)
#   --dry-run            Show what would be uploaded without actually uploading
#   --parallel N         Upload N files in parallel (default: 4)
#
################################################################################

set -euo pipefail

# Default configuration
DESTINATION="/inputs/eqtl_data_hg19/"
DRY_RUN=false
PARALLEL=4
MANIFEST="data/source/public/eqtl_processed/processing_manifest.csv"
UPLOAD_LOG="scripts/logs/eqtl_upload_$(date +%Y%m%d_%H%M%S).log"

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --destination)
      DESTINATION="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --parallel)
      PARALLEL="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      echo "Usage: $0 [--destination PATH] [--dry-run] [--parallel N]"
      exit 1
      ;;
  esac
done

# Create log directory
mkdir -p "$(dirname "$UPLOAD_LOG")"

# Logging functions
log() {
  echo "[$(date +%Y-%m-%d\ %H:%M:%S)] $*" | tee -a "$UPLOAD_LOG"
}

log_error() {
  echo "[$(date +%Y-%m-%d\ %H:%M:%S)] ERROR: $*" | tee -a "$UPLOAD_LOG" >&2
}

# Verify prerequisites
log "================================================================"
log "eQTL File Upload to DNAnexus"
log "================================================================"
log ""
log "Configuration:"
log "  Destination: $DESTINATION"
log "  Dry run: $DRY_RUN"
log "  Parallel uploads: $PARALLEL"
log "  Manifest: $MANIFEST"
log ""

# Check dx CLI
if ! command -v dx &> /dev/null; then
  log_error "dx CLI not found. Please install DNAnexus SDK."
  exit 1
fi

# Check authentication
if ! dx whoami &> /dev/null; then
  log_error "Not authenticated to DNAnexus. Run 'dx login' first."
  exit 1
fi

PROJECT=$(dx env | grep "Current workspace" | awk '{print $3}')
log "Current project: $PROJECT"
log ""

# Check manifest
if [[ ! -f "$MANIFEST" ]]; then
  log_error "Processing manifest not found: $MANIFEST"
  log_error "Run scripts/generate_lifted_eqtl_files.R first."
  exit 1
fi

# Count files
TOTAL_FILES=$(tail -n +2 "$MANIFEST" | wc -l | xargs)
log "Files to upload: $TOTAL_FILES"
log ""

# Create destination directory on platform
if [[ "$DRY_RUN" == "false" ]]; then
  log "Creating destination directory: $DESTINATION"
  dx mkdir -p "$DESTINATION" 2>/dev/null || true
  log ""
fi

# Upload tracking
UPLOAD_MANIFEST="scripts/logs/eqtl_upload_manifest_$(date +%Y%m%d_%H%M%S).csv"
echo "gene,cell_type,local_path,local_md5,file_id,platform_md5,verified" > "$UPLOAD_MANIFEST"

SUCCESS_COUNT=0
FAILURE_COUNT=0

# Read manifest and upload files
log "Starting upload..."
log "================================================================"
log ""

# Process manifest line by line (skip header)
tail -n +2 "$MANIFEST" | while IFS=, read -r gene cell_type combination local_path snp_count local_md5 file_size; do
  # Remove quotes from CSV fields
  gene=$(echo "$gene" | tr -d '"')
  cell_type=$(echo "$cell_type" | tr -d '"')
  local_path=$(echo "$local_path" | tr -d '"')
  local_md5=$(echo "$local_md5" | tr -d '"')

  FILENAME=$(basename "$local_path")

  log "Processing: $gene / $cell_type"
  log "  File: $FILENAME"
  log "  Local MD5: $local_md5"

  if [[ "$DRY_RUN" == "true" ]]; then
    log "  DRY RUN: Would upload to ${DESTINATION}${FILENAME}"
    echo "$gene,$cell_type,$local_path,$local_md5,DRY_RUN,DRY_RUN,DRY_RUN" >> "$UPLOAD_MANIFEST"
    log ""
    continue
  fi

  # Check if file exists locally
  if [[ ! -f "$local_path" ]]; then
    log_error "  Local file not found: $local_path"
    echo "$gene,$cell_type,$local_path,$local_md5,ERROR,ERROR,false" >> "$UPLOAD_MANIFEST"
    ((FAILURE_COUNT++)) || true
    log ""
    continue
  fi

  # Upload file
  log "  Uploading..."
  if ! FILE_ID=$(dx upload "$local_path" --destination "${DESTINATION}${FILENAME}" --brief 2>&1); then
    log_error "  Upload failed: $FILE_ID"
    echo "$gene,$cell_type,$local_path,$local_md5,ERROR,ERROR,false" >> "$UPLOAD_MANIFEST"
    ((FAILURE_COUNT++)) || true
    log ""
    continue
  fi

  log "  File ID: $FILE_ID"

  # Wait for file to be closed (DNAnexus processes uploads asynchronously)
  log "  Waiting for file to be closed..."
  sleep 2
  dx wait "$FILE_ID" 2>&1 | grep -v "^Waiting" || true

  # Get MD5 from platform
  log "  Verifying MD5 hash..."
  PLATFORM_MD5=$(dx describe "$FILE_ID" --json | python3 -m json.tool | grep '"md5"' | cut -d'"' -f4)

  if [[ -z "$PLATFORM_MD5" ]]; then
    log_error "  Could not retrieve platform MD5"
    echo "$gene,$cell_type,$local_path,$local_md5,$FILE_ID,ERROR,false" >> "$UPLOAD_MANIFEST"
    ((FAILURE_COUNT++)) || true
    log ""
    continue
  fi

  log "  Platform MD5: $PLATFORM_MD5"

  # Verify hashes match
  if [[ "$local_md5" == "$PLATFORM_MD5" ]]; then
    log "  VERIFIED: MD5 hashes match"
    echo "$gene,$cell_type,$local_path,$local_md5,$FILE_ID,$PLATFORM_MD5,true" >> "$UPLOAD_MANIFEST"
    ((SUCCESS_COUNT++)) || true
  else
    log_error "  FAILED: MD5 mismatch!"
    log_error "    Expected: $local_md5"
    log_error "    Got:      $PLATFORM_MD5"
    echo "$gene,$cell_type,$local_path,$local_md5,$FILE_ID,$PLATFORM_MD5,false" >> "$UPLOAD_MANIFEST"
    ((FAILURE_COUNT++)) || true
  fi

  log ""
done

# Summary
log "================================================================"
log "Upload Complete"
log "================================================================"
log ""
log "Summary:"
log "  Total files: $TOTAL_FILES"
log "  Successful: $SUCCESS_COUNT"
log "  Failed: $FAILURE_COUNT"
log ""
log "Upload manifest: $UPLOAD_MANIFEST"
log "Upload log: $UPLOAD_LOG"
log ""

if [[ "$DRY_RUN" == "true" ]]; then
  log "DRY RUN completed. No files were uploaded."
  log "Remove --dry-run flag to perform actual upload."
elif [[ $FAILURE_COUNT -gt 0 ]]; then
  log_error "Upload completed with $FAILURE_COUNT failures."
  log_error "Review log for details: $UPLOAD_LOG"
  exit 1
else
  log "All files uploaded and verified successfully!"
fi
