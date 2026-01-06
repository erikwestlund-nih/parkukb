#!/usr/bin/env python3

import subprocess
import csv
from collections import defaultdict

print("Checking extraction completeness...")
print()

# Read manifest
print("Reading manifest...")
expected = defaultdict(int)
with open('data/final/public/gene_cell_manifest_v1.0.csv') as f:
    reader = csv.DictReader(f)
    for row in reader:
        chr_num = row['chromosome']
        expected[chr_num] += 1

print(f"Expected total: {sum(expected.values())} combinations")
print()

# Check each chromosome
print("Chr | Expected | Actual | Status")
print("----+----------+--------+--------")

total_expected = 0
total_actual = 0
missing_chrs = []

for chr_num in sorted(expected.keys(), key=lambda x: int(x) if x.isdigit() else 99):
    exp_count = expected[chr_num]
    total_expected += exp_count

    # Count actual files
    cmd = f"dx find data --path /outputs/extracted_genotypes/chr{chr_num}/ --name '*.bgen' --brief"
    try:
        result = subprocess.run(cmd, shell=True, capture_output=True, text=True, check=True)
        actual_count = len([line for line in result.stdout.strip().split('\n') if line])
    except:
        actual_count = 0

    total_actual += actual_count

    status = "OK" if actual_count == exp_count else "MISSING" if actual_count < exp_count else "EXTRA"
    if status != "OK":
        missing_chrs.append(chr_num)

    print(f"{chr_num:>3} | {exp_count:>8} | {actual_count:>6} | {status}")

print("----+----------+--------+--------")
print(f"TOT | {total_expected:>8} | {total_actual:>6} | {'OK' if total_expected == total_actual else 'MISMATCH'}")
print()

if missing_chrs:
    print(f"⚠️  Incomplete chromosomes: {', '.join(missing_chrs)}")
else:
    print("✓ All chromosomes complete!")
