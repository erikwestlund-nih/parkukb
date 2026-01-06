#!/bin/bash

# Clean up duplicate chr6 extraction files
# Keep oldest version of each file, remove newer duplicates

set -e

source .venv/bin/activate

echo "Finding duplicate files in chr6..."
dx find data --path /outputs/extracted_genotypes/chr6/ --name "*.bgen" --json > /tmp/chr6_files.json

python3 << 'PYTHON_SCRIPT'
import json
from collections import defaultdict

with open('/tmp/chr6_files.json') as f:
    files = json.load(f)

by_name = defaultdict(list)

for f in files:
    name = f['describe']['name']
    file_id = f['id']
    # Use creation time from file ID (file IDs are roughly chronological)
    by_name[name].append(file_id)

# Find duplicates
dups = {k: v for k, v in by_name.items() if len(v) > 1}

print(f"Total files: {len(files)}")
print(f"Unique names: {len(by_name)}")
print(f"Duplicates: {len(dups)}")
print()

if dups:
    print(f"Removing {sum(len(v) - 1 for v in dups.values())} duplicate files...")
    print()

    # For each duplicate set, keep the first (oldest) and remove the rest
    for name, file_ids in sorted(dups.items()):
        print(f"{name}: keeping {file_ids[0]}, removing {len(file_ids) - 1} duplicate(s)")
        for file_id in file_ids[1:]:
            print(f"  Removing {file_id}")
            import subprocess
            subprocess.run(['dx', 'rm', file_id], check=True)

print()
print("Cleanup complete!")
PYTHON_SCRIPT

# Verify final count
FINAL_COUNT=$(dx find data --path /outputs/extracted_genotypes/chr6/ --name "*.bgen" --brief | wc -l)
echo ""
echo "Final file count: $FINAL_COUNT (should be 121)"
