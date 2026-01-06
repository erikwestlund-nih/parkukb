# eQTL File Locations on DNAnexus

**Date**: 2025-10-25
**Platform**: UK Biobank Research Analysis Platform (DNAnexus)
**Status**: Files uploaded

---

## File Locations

### Primary eQTL Directory
**Path**: `/data/gers/eqtl_filtered/`

**Expected Files**: ~935 gene-cell combination files
- Format: `{GENE}_{CELLTYPE}_sumstats.txt`
- Example: `ABCB1_Ast_sumstats.txt`, `LRRK2_Mic_sumstats.txt`

### File Naming Convention
```
{GENE}_{CELLTYPE}_sumstats.txt

Where:
  GENE = One of 85 druggable genome genes (HGNC symbol)
  CELLTYPE = One of 11 cell types (see below)
```

### Cell Types (11 total)
**Brain (9):**
- Ast - Astrocytes
- Exc - Excitatory neurons
- Inh - Inhibitory neurons
- Mic - Microglia
- Oli - Oligodendrocytes
- OPC - Oligodendrocyte precursor cells
- End - Endothelial cells
- Per - Pericytes
- VLMC - Vascular leptomeningeal cells

**Immune (2):**
- bcell - B cells
- bmem - Memory B cells

---

## eQTL Data Format

### Expected Columns
Based on harmonize_eqtl_data.R requirements:

**Required:**
- SNP identifier (snp, variant_id, rsid, id, marker)
- Chromosome (chr, chromosome, chrom)
- Position (pos, position, bp)
- Effect size (beta, slope, effect, log_or)
- P-value (pval, p_value, p)

**Optional:**
- Reference allele (ref, ref_allele, a1)
- Alternate allele (alt, alt_allele, a2)
- Standard error (se, std_error, stderr)
- Sample size (n, n_samples, sample_size)

### Critical Metadata to Verify

**1. Genome Build:**
- **CRITICAL**: Must verify if eQTL coordinates are hg19 or hg38
- UK Biobank genotypes are hg19/GRCh37
- v1 bug: Used hg38 eQTL with hg19 genotypes → 0% SNP matching
- **ACTION REQUIRED**: Check first file to determine build

**2. Chromosome Format:**
- May use: "chr1", "Chr1", "CHR1", "1"
- normalize_chromosome() handles all formats
- Final output: "1", "2", ..., "22", "X", "Y", "MT"

**3. SNP ID Format:**
- May use: rsID (rs123456), chr:pos, chr:pos:ref:alt
- Must match UK Biobank genotype format for extraction
- **ACTION REQUIRED**: Document SNP ID format in first file

**4. Effect Size Column:**
- Multiple columns possible: beta_nominal, beta_adjusted, slope
- select_effect_column() resolves ambiguity
- Preference order: beta > slope > effect > log_or

---

## Data Source

### Original eQTL Source
**Expected**: PsychENCODE or similar brain/immune eQTL dataset

**To Document:**
- [ ] Data source name and publication
- [ ] Genome build
- [ ] Sample size (per cell type)
- [ ] QC filters applied
- [ ] Date downloaded
- [ ] Original file format

---

## File Inspection Script

Create this script to run on DNAnexus platform to catalog eQTL files:

**Script**: `scripts/catalog_eqtl_files.sh`

```bash
#!/bin/bash
# Run on DNAnexus platform to catalog eQTL files

EQTL_DIR="/data/gers/eqtl_filtered"

echo "Cataloging eQTL files on DNAnexus..."
echo "Directory: $EQTL_DIR"
echo ""

# Count files
TOTAL=$(dx ls $EQTL_DIR | wc -l)
echo "Total files: $TOTAL"
echo ""

# Cell type distribution
echo "Cell type distribution:"
for cell in Ast Exc Inh Mic Oli OPC End Per VLMC bcell bmem; do
  count=$(dx ls $EQTL_DIR | grep "_${cell}_" | wc -l)
  printf "  %-8s: %3d files\n" "$cell" "$count"
done
echo ""

# Sample 5 files for inspection
echo "Sample files:"
dx ls $EQTL_DIR | head -5
echo ""

# Get file IDs for first file of each cell type
echo "File IDs (sample):"
for cell in Ast bcell; do
  first_file=$(dx ls $EQTL_DIR | grep "_${cell}_" | head -1)
  if [ -n "$first_file" ]; then
    file_id=$(dx describe "$EQTL_DIR/$first_file" --json | jq -r '.id')
    echo "  $first_file: $file_id"
  fi
done
echo ""

# Inspect first brain and immune file
echo "Inspecting ABCB1_Ast_sumstats.txt (brain)..."
BRAIN_FILE="ABCB1_Ast_sumstats.txt"
if dx describe "$EQTL_DIR/$BRAIN_FILE" &>/dev/null; then
  echo "  Downloading header..."
  dx cat "$EQTL_DIR/$BRAIN_FILE" | head -5

  echo ""
  echo "  File details:"
  dx describe "$EQTL_DIR/$BRAIN_FILE" --json | jq '{
    id: .id,
    size: .size,
    created: .created,
    modified: .modified
  }'
fi
echo ""

# Save file list
OUTPUT="eqtl_file_manifest.txt"
dx ls $EQTL_DIR > $OUTPUT
echo "Saved file list to: $OUTPUT"
dx upload $OUTPUT --destination /data/gers/
```

---

## Manifest Generation Requirements

For each gene-cell combination, the manifest must include:

**From eQTL File:**
- eqtl_file_id (DNAnexus file ID)
- eqtl_snp_count (number of SNPs in file)
- data_source (e.g., "PsychENCODE")
- genome_build (hg19 or hg38)

**From Gene Coordinates:**
- chromosome (normalized: 1-22, X, Y, MT)
- gene_start (hg19 coordinates)
- gene_end (hg19 coordinates)

**Calculated:**
- window_start (gene_start - 100kb, clamped to 1)
- window_end (gene_end + 100kb, clamped to chr_length)

**Metadata:**
- created_date (manifest generation date)
- version (manifest version, e.g., "1.0")

---

## Next Steps

1. **Run catalog script on DNAnexus** to get file IDs and validate upload
2. **Inspect first file** to determine:
   - Genome build (hg19 vs hg38)
   - Column names
   - SNP ID format
   - Chromosome format
3. **Test harmonization** on sample file
4. **Generate full manifest** for all 935 combinations
5. **Validate** against v1 gene-cell combinations

---

## Critical Verification Checklist

Before proceeding with manifest generation:

- [ ] Confirm all eQTL files uploaded to `/data/gers/eqtl_filtered/`
- [ ] Verify file count (~935 expected)
- [ ] Identify genome build (hg19 vs hg38)
- [ ] Document SNP ID format
- [ ] Test harmonize_eqtl_data() on sample file
- [ ] Verify chromosome normalization works
- [ ] Check for missing gene-cell combinations
- [ ] Document data source and provenance

---

## Known Issues from v1

### Issue 1: Coordinate System Mismatch
**v1 Problem**: hg38 eQTL coordinates with hg19 genotypes
**v1 Result**: 0% SNP matching rate
**v2 Solution**: Verify and document coordinate system, liftover if needed

### Issue 2: Immune eQTL Liftover
v1 had separate immune_eqtl_liftover job to convert coordinates.
Check if this was applied to current files.

### Issue 3: Missing Combinations
v1 production: 869/935 combinations successful (93%)
Missing combinations due to:
- Insufficient SNPs in eQTL data
- Low eQTL signal
- Biological constraints (e.g., DRD1)

---

## File Size Estimates

**Per File:**
- Small: ~100-500 SNPs, ~10-50 KB
- Medium: ~500-2000 SNPs, ~50-200 KB
- Large: ~2000-10000 SNPs, ~200-1000 KB

**Total Dataset:**
- ~935 files × ~100 KB average = ~90-100 MB total

---

## Summary

eQTL files expected at `/data/gers/eqtl_filtered/` on DNAnexus platform. Next step: Run catalog script to get file IDs, verify upload, and inspect first file to determine genome build and format details critical for harmonization.
