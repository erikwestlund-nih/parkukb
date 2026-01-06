#!/bin/bash
# Patch dx-docker to fix Python 3 compatibility issue

set -e

DX_DOCKER_PATH=$(which dx-docker)

if [ -z "$DX_DOCKER_PATH" ]; then
    echo "ERROR: dx-docker not found in PATH"
    exit 1
fi

echo "Patching dx-docker at: $DX_DOCKER_PATH"

# Backup original
cp "$DX_DOCKER_PATH" "${DX_DOCKER_PATH}.backup"

# Fix the bytes/string issue
sed -i 's/subprocess.check_output(cmd, stderr=subprocess.STDOUT)/subprocess.check_output(cmd, stderr=subprocess.STDOUT).decode("utf-8")/g' "$DX_DOCKER_PATH"

echo "Patch applied successfully!"
echo "Backup saved to: ${DX_DOCKER_PATH}.backup"
