#!/bin/bash
# BGEN Diagnostic Script
# Tests both bgenix and qctool to determine why extractions return 0 SNPs

set -e

BGEN_FILE="${1:-ukb22828_c1_b0_v3.bgen}"
BGI_FILE="${BGEN_FILE}.bgi"

echo "=========================================="
echo "BGEN Diagnostic Script"
echo "=========================================="
echo "File: $BGEN_FILE"
echo ""

# 1. File validation
echo "1. FILE VALIDATION"
echo "------------------"
if [ ! -f "$BGEN_FILE" ]; then
  echo "ERROR: BGEN file not found: $BGEN_FILE"
  exit 1
fi

if [ ! -f "$BGI_FILE" ]; then
  echo "ERROR: Index file not found: $BGI_FILE"
  exit 1
fi

if [ ! -s "$BGI_FILE" ]; then
  echo "ERROR: Index file is empty"
  exit 1
fi

echo "BGEN file: $(ls -lh "$BGEN_FILE" | awk '{print $5}')"
echo "Index file: $(ls -lh "$BGI_FILE" | awk '{print $5}')"
echo ""

# 2. Tool versions
echo "2. TOOL VERSIONS"
echo "----------------"
if command -v qctool >/dev/null 2>&1; then
  QCTOOL_VER=$(qctool 2>&1 | grep -i version | head -1 || echo "unknown")
  echo "qctool: $QCTOOL_VER"
else
  echo "qctool: NOT FOUND"
fi

if command -v bgenix >/dev/null 2>&1; then
  BGENIX_VER=$(bgenix 2>&1 | grep -i version | head -1 || echo "unknown")
  echo "bgenix: $BGENIX_VER"
else
  echo "bgenix: NOT FOUND"
fi
echo ""

# 3. Test bgenix (faster)
echo "3. TESTING BGENIX -list"
echo "-----------------------"
BGENIX_SUCCESS=0
if command -v bgenix >/dev/null 2>&1; then
  if bgenix -g "$BGEN_FILE" -list 2>&1 | head -15 > /tmp/bgenix_test.txt; then
    if grep -q "alternate_ids\|SNPID" /tmp/bgenix_test.txt; then
      echo "First 10 variants:"
      cat /tmp/bgenix_test.txt | head -12

      # Extract chromosome and position info
      CHR=$(awk 'NR>1 && NF>=2 {print $1; exit}' /tmp/bgenix_test.txt)
      MIN_POS=$(awk 'NR>1 && NF>=2 {print $2}' /tmp/bgenix_test.txt | sort -n | head -1)
      MAX_POS=$(awk 'NR>1 && NF>=2 {print $2}' /tmp/bgenix_test.txt | sort -n | tail -1)

      echo ""
      echo "Chromosome naming: '$CHR'"
      echo "Position range (sample): $MIN_POS - $MAX_POS"
      BGENIX_SUCCESS=1
      TOOL_CHR="$CHR"
    fi
  fi

  if [ $BGENIX_SUCCESS -eq 0 ]; then
    echo "FAILED: Could not list variants with bgenix"
    cat /tmp/bgenix_test.txt 2>/dev/null || echo "(no output)"
  fi
else
  echo "SKIPPED: bgenix not available"
fi
echo ""

# 4. Test qctool
echo "4. TESTING QCTOOL"
echo "-----------------"
QCTOOL_SUCCESS=0
if command -v qctool >/dev/null 2>&1; then
  # Try to get basic stats
  if qctool -g "$BGEN_FILE" -snp-stats -osnp /dev/stdout 2>&1 | head -15 > /tmp/qctool_test.txt; then
    if grep -qE "chromosome|SNPID|rsid" /tmp/qctool_test.txt; then
      echo "First 10 variants:"
      cat /tmp/qctool_test.txt | head -12

      # Extract info
      CHR=$(awk 'NR>1 && NF>=2 {print $1; exit}' /tmp/qctool_test.txt)
      MIN_POS=$(awk 'NR>1 && NF>=2 {print $2}' /tmp/qctool_test.txt | sort -n | head -1)
      MAX_POS=$(awk 'NR>1 && NF>=2 {print $2}' /tmp/qctool_test.txt | sort -n | tail -1)

      echo ""
      echo "Chromosome naming: '$CHR'"
      echo "Position range (sample): $MIN_POS - $MAX_POS"
      QCTOOL_SUCCESS=1
      TOOL_CHR="$CHR"
    fi
  fi

  if [ $QCTOOL_SUCCESS -eq 0 ]; then
    echo "FAILED: Could not list variants with qctool"
    cat /tmp/qctool_test.txt 2>/dev/null || echo "(no output)"
  fi
else
  echo "SKIPPED: qctool not available"
fi
echo ""

# 5. Diagnosis
echo "=========================================="
echo "DIAGNOSIS"
echo "=========================================="

if [ $BGENIX_SUCCESS -eq 1 ] || [ $QCTOOL_SUCCESS -eq 1 ]; then
  echo "STATUS: Variants detected"
  echo ""
  echo "Chromosome naming format: '$TOOL_CHR'"
  echo ""
  echo "RECOMMENDATION:"
  echo "----------------"

  if [ $BGENIX_SUCCESS -eq 1 ]; then
    echo "Use bgenix for speed (if -og supported):"
    echo "  bgenix -g INPUT.bgen -incl-range ${TOOL_CHR}:START-END -og OUTPUT.bgen"
    echo ""
    echo "WARNING: If -og not supported, bgenix output is malformed with redirection"
  fi

  if [ $QCTOOL_SUCCESS -eq 1 ]; then
    echo "Use qctool for reliability:"
    echo "  qctool -g INPUT.bgen -s INPUT.sample -incl-range ${TOOL_CHR}:START-END -og OUTPUT.bgen -os OUTPUT.sample"
  fi

  echo ""
  echo "CRITICAL: Use chromosome format '${TOOL_CHR}' not '1' or 'chr1'"
  exit 0
else
  echo "STATUS: No variants found"
  echo ""
  echo "POSSIBLE CAUSES:"
  echo "  - Index mismatch or corruption"
  echo "  - Wrong chromosome naming (tried numeric, need 'chr' prefix or vice versa)"
  echo "  - BGEN file is empty or corrupted"
  echo "  - Tool version incompatibility"
  echo ""
  echo "TROUBLESHOOTING:"
  echo "  1. Regenerate index: bgenix -g $BGEN_FILE -index"
  echo "  2. Check file type: file $BGEN_FILE"
  echo "  3. Verify not encrypted: head -c 100 $BGEN_FILE | od -c"
  exit 1
fi
