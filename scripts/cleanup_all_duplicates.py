#!/usr/bin/env python3

import subprocess
import json
from collections import defaultdict

def cleanup_chromosome(chr_num):
    """Remove duplicate files for a chromosome, keeping oldest version."""

    print(f"\n{'='*60}")
    print(f"Cleaning chromosome {chr_num}")
    print('='*60)

    # Get all files
    cmd = f"dx find data --path /outputs/extracted_genotypes/chr{chr_num}/ --name '*.bgen' --json"
    result = subprocess.run(cmd, shell=True, capture_output=True, text=True, check=True)
    files = json.loads(result.stdout)

    if not files:
        print(f"No files found for chr{chr_num}")
        return 0, 0

    # Group by name
    by_name = defaultdict(list)
    for f in files:
        name = f['describe']['name']
        file_id = f['id']
        by_name[name].append(file_id)

    # Find duplicates
    dups = {k: v for k, v in by_name.items() if len(v) > 1}

    total_files = len(files)
    unique_names = len(by_name)
    dup_count = len(dups)
    files_to_remove = sum(len(v) - 1 for v in dups.values())

    print(f"Total files: {total_files}")
    print(f"Unique combinations: {unique_names}")
    print(f"Duplicates: {dup_count} combinations with {files_to_remove} extra files")

    if not dups:
        print("✓ No duplicates found")
        return unique_names, 0

    # Remove duplicates (keep first/oldest, remove rest)
    removed = 0
    for name, file_ids in sorted(dups.items()):
        # Keep first, remove rest
        for file_id in file_ids[1:]:
            try:
                subprocess.run(['dx', 'rm', file_id], check=True, capture_output=True)
                removed += 1
            except subprocess.CalledProcessError as e:
                print(f"  Error removing {file_id}: {e}")

    print(f"✓ Removed {removed} duplicate files")
    return unique_names, removed

# Main script
print("="*60)
print("Cleaning up duplicate extraction files")
print("="*60)

chromosomes = [str(i) for i in range(1, 23)] + ['X']

total_removed = 0
total_unique = 0

for chr_num in chromosomes:
    unique, removed = cleanup_chromosome(chr_num)
    total_unique += unique
    total_removed += removed

print(f"\n{'='*60}")
print("Summary")
print('='*60)
print(f"Total unique combinations: {total_unique}")
print(f"Total duplicates removed: {total_removed}")
print(f"\nFinal check:")
subprocess.run(['python3', 'scripts/check_extraction_completeness.py'])
