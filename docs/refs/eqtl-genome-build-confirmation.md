# eQTL Genome Build Confirmation

## Summary

After systematic audit of all 22 source eQTL files, we confirmed the genome builds:

- **PsychENCODE brain files (7)**: hg38 - require liftOver to hg19
- **Immune cell files (11)**: hg19 - NO liftOver needed

## Evidence

### v1 Project Confirmation

The v1 project (`/Users/erikwestlund/code/parkukb`) contains a dedicated `immune_eqtl_liftover` job that performed liftOver **FROM hg19 TO hg38**:

```r
# From /Users/erikwestlund/code/parkukb/jobs/immune_eqtl_liftover/resources/liftover_functions.R

lifted_variants <- snp_modifyBuild(
    info_snp = liftover_data,
    from = "hg19",      # Source genome build
    to = "hg38",        # Target genome build
    liftOver = "/usr/local/bin/liftOver",
    check_reverse = TRUE
)
```

This confirms immune files were originally in hg19 and were converted TO hg38 for v1 analysis.

### File Format Differences

**PsychENCODE Brain Files:**
- Explicit column names: `chr38`, `pos38`
- 13 columns total
- Clear genome build indicators in column names

**Immune Cell Files:**
- Generic column names: `CHR`, `POS`
- 20 columns total
- No explicit build indicator (because hg19 was standard when created)

## Processing Strategy for v2

### Brain Files (hg38 -> hg19)

**Already processed (6/7):**
- Ast, End, Exc, Inh, Mic, Oli

**Remaining (1):**
- OPC (573 MB) - same format, use existing pipeline

**Processing:**
1. Use `liftover_coordinates()` function
2. Apply hg38 -> hg19 coordinate conversion
3. Extract gene-specific data
4. Generate with MD5 hashes

### Immune Files (already hg19)

**Files (11 total):**
- bmem, bin, cd4nc, cd4sox4, cd8et, cd8nc, cd8s100b, dc, monoc, mononc, nk, nkr, plasma

**Processing:**
1. NO liftOver needed - coordinates already match UK Biobank
2. Reformat to match output structure:
   - Rename CHR -> chr19, POS -> pos19
   - Extract gene-specific data
   - Add metadata columns for consistency
3. Generate MD5 hashes

## Implementation

### Brain Files

Use existing `process_eqtl_data()` function which includes:
- Column detection (chr38/pos38)
- liftOver application
- Gene filtering

### Immune Files

Create `process_immune_eqtl_data()` function:
- Column detection (CHR/POS - already hg19)
- Rename to chr19/pos19 for clarity
- Gene filtering
- Match output format of brain files

## File Inventory

### Clean Files (18 total)

**Brain (7):**
1. celltype-eqtl-sumstats.Ast.tsv.gz - PROCESSED
2. celltype-eqtl-sumstats.End.tsv.gz - PROCESSED
3. celltype-eqtl-sumstats.Exc.tsv.gz - PROCESSED
4. celltype-eqtl-sumstats.Inh.tsv.gz - PROCESSED
5. celltype-eqtl-sumstats.Mic.tsv.gz - PROCESSED
6. celltype-eqtl-sumstats.Oli.tsv.gz - PROCESSED
7. celltype-eqtl-sumstats.OPC.tsv.gz - PENDING

**Immune (11):**
1. bmem_eqtl_table.tsv.gz
2. bin_eqtl_table.tsv.gz
3. cd4nc_eqtl_table.tsv.gz
4. cd4sox4_eqtl_table.tsv.gz
5. cd8et_eqtl_table.tsv.gz
6. cd8nc_eqtl_table.tsv.gz
7. cd8s100b_eqtl_table.tsv.gz
8. dc_eqtl_table.tsv.gz
9. monoc_eqtl_table.tsv.gz
10. mononc_eqtl_table.tsv.gz
11. nk_eqtl_table.tsv.gz
12. nkr_eqtl_table.tsv.gz
13. plasma_eqtl_table.tsv.gz

### Deleted Duplicates (4)
- bin_eqtl_table.corrupted.tsv.gz
- bin_eqtl_table.IN_QUESTION.tsv.gz
- bmem_eqtl_table.IN_QUESTION.tsv.gz
- cd4et_eqtl_table.IN_QUESTION.tsv.gz

## Next Steps

1. Process OPC brain file with existing pipeline
2. Create immune file processing function (no liftOver)
3. Process all 11 immune files
4. Combine all 18 processed files (7 brain + 11 immune)
5. Update manifest generation to use complete set
6. Upload all files to DNAnexus with hash verification

## References

- v1 immune liftover job: `/Users/erikwestlund/code/parkukb/jobs/immune_eqtl_liftover/`
- v1 liftover functions: `resources/liftover_functions.R`
- Audit script: `scripts/audit_eqtl_files.R`
