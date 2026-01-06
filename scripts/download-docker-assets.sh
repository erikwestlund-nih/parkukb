#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ASSETS_DIR="$PROJECT_ROOT/docker-assets"

echo "================================================================"
echo "Downloading Docker Build Assets"
echo "================================================================"
echo ""

# Create assets directory
mkdir -p "$ASSETS_DIR/prscs-ld-ref"

# Download PRS-CS 1000 Genomes LD reference panel (European population)
echo "Downloading PRS-CS LD reference panel (4.3GB)..."
cd "$ASSETS_DIR/prscs-ld-ref"

if [ -f "ldblk_1kg_eur.tar.gz" ]; then
    echo "Archive already exists, skipping download"
else
    wget --no-check-certificate -O ldblk_1kg_eur.tar.gz \
        "https://personal.broadinstitute.org/hhuang//public//PRS-CSx/Reference/1KG/ldblk_1kg_eur.tar.gz"
fi

# Extract with proper permissions
echo "Extracting LD reference panel..."
if [ -d "ldblk_1kg_eur" ]; then
    echo "Already extracted, skipping"
else
    tar -xzf ldblk_1kg_eur.tar.gz
    echo "Cleaning up archive..."
    rm -f ldblk_1kg_eur.tar.gz
fi

# Verify extraction
if [ -d "ldblk_1kg_eur" ]; then
    echo ""
    echo "================================================================"
    echo "Download complete!"
    echo "================================================================"
    echo "LD reference panel location: $ASSETS_DIR/prscs-ld-ref/ldblk_1kg_eur"
    echo "Size: $(du -sh ldblk_1kg_eur | cut -f1)"
    echo ""
else
    echo "ERROR: Extraction failed"
    exit 1
fi
