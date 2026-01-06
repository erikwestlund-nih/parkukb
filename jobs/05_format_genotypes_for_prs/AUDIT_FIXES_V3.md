# Job 05 Audit Fixes - Round 4

## Issue 4: dx-docker Requires docker2aci (CRITICAL)

**Issue:** Job fails with "FileNotFoundError: [Errno 2] No such file or directory: 'docker2aci'" when trying to run dx-docker pull. The dx-docker tool requires docker2aci which is not available in the base Ubuntu 20.04 image.

**Root Cause:**
- Script uses dx-docker pull at runtime to fetch container
- dx-docker internally calls docker2aci for conversion
- docker2aci is not installed in execution environment
- Cannot install it via apt (not in standard repositories)

**Solution Options:**
1. Use swiss-army-knife applet (has genomic tools pre-installed)
2. Download plink2 and bgenix binaries directly
3. Create and bundle Docker asset properly

**Chosen Solution:** Use swiss-army-knife applet which already has plink2 and bgenix installed. This avoids Docker complexities entirely.

**Alternative Approach:** If swiss-army-knife doesn't work, download static plink2 binary from:
https://www.cog-genomics.org/plink/2.0/

**Status:** Investigating best approach

## Files to Modify

1. **jobs/05_format_genotypes_for_prs/dxapp.json**
   - Consider changing runSpec to use swiss-army-knife
   - OR keep current setup and download binaries in script

2. **jobs/05_format_genotypes_for_prs/src/format_genotypes.sh**
   - Replace all dx-docker calls with direct binary execution
   - Download plink2 and bgenix if needed
   - Keep all QC logic unchanged

## Testing Required

- Deploy updated applet
- Run test with APOE_Ast
- Verify all 6 output files created
- Confirm QC summary matches expectations
