#!/bin/bash
# Diagnostic script to test DNAnexus environment

set -e -x -o pipefail

echo "=== Environment Diagnostic ==="
echo "Bash version: $BASH_VERSION"
echo "User: $(whoami)"
echo "Working directory: $(pwd)"
echo ""

echo "=== Testing array operations ==="
TEST_ARRAY=($(echo "one two three"))
echo "Array length: ${#TEST_ARRAY[@]}"
echo "Array contents: ${TEST_ARRAY[*]}"
echo ""

echo "=== Testing Docker ==="
if command -v docker &> /dev/null; then
    echo "Docker command found"
    docker --version || echo "Docker version check failed"
    docker info || echo "Docker info failed"
else
    echo "ERROR: Docker command not found"
fi
echo ""

echo "=== Testing Docker pull ==="
docker pull ghcr.io/jhbiostatcenter/parkukb-analysis:2.3 || echo "Docker pull failed"
echo ""

echo "=== Diagnostic complete ==="
