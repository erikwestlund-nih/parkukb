#!/usr/bin/env python3
"""Generate a minimal PLINK .bed file for testing.

PLINK BED format:
- Magic bytes: 0x6C 0x1B (bed file signature)
- Mode byte: 0x01 (SNP-major mode)
- Genotype data: 2 bits per genotype, packed 4 genotypes per byte
  00 = homozygous for allele 1
  01 = missing genotype
  10 = heterozygous
  11 = homozygous for allele 2
"""

import struct

# 5 individuals, 10 SNPs
n_individuals = 5
n_snps = 10

# Synthetic genotypes (5 individuals x 10 SNPs)
# Using 0, 1, 2 for A1/A1, A1/A2, A2/A2
genotypes = [
    [2, 1, 0, 2, 1],  # SNP 1: rs429358
    [0, 2, 1, 0, 2],  # SNP 2: rs7412
    [1, 1, 2, 0, 1],  # SNP 3: rs439401
    [2, 0, 1, 2, 0],  # SNP 4: rs769449
    [0, 1, 0, 1, 2],  # SNP 5: rs405509
    [1, 2, 1, 0, 1],  # SNP 6: rs440446
    [2, 1, 2, 1, 0],  # SNP 7: rs2075650
    [0, 0, 1, 2, 1],  # SNP 8: rs157580
    [1, 2, 0, 1, 2],  # SNP 9: rs283815
    [2, 1, 1, 0, 2],  # SNP 10: rs4420638
]

# Convert genotype encoding (0,1,2) to PLINK BED encoding
# 0 -> 0b00 (homozygous A1)
# 1 -> 0b10 (heterozygous)
# 2 -> 0b11 (homozygous A2)
def encode_genotype(g):
    if g == 0:
        return 0b00
    elif g == 1:
        return 0b10
    elif g == 2:
        return 0b11
    else:
        return 0b01  # missing

with open('test_chr19.bed', 'wb') as f:
    # Write magic bytes and mode
    f.write(struct.pack('BBB', 0x6C, 0x1B, 0x01))

    # Write genotype data (SNP-major mode)
    for snp_genotypes in genotypes:
        # Pack 4 genotypes per byte (2 bits each)
        # For 5 individuals, we need 2 bytes (can fit 8 genotypes)
        byte_data = []
        for i in range(0, n_individuals, 4):
            byte_val = 0
            for j in range(4):
                if i + j < n_individuals:
                    g = encode_genotype(snp_genotypes[i + j])
                else:
                    g = 0b01  # pad with missing
                byte_val |= (g << (j * 2))
            byte_data.append(byte_val)

        f.write(struct.pack('B' * len(byte_data), *byte_data))

print("Generated test_chr19.bed with 5 individuals and 10 SNPs")
