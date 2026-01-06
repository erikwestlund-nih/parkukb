# Job 02 Deployment Guide

## Quick Reference

**Version**: 2.0.1
**Status**: Ready for deployment
**Platform**: UK Biobank RAP (DNAnexus)

---

## Pre-Deployment Checklist

- [x] Sex field encoding bug fixed (v2.0.1)
- [x] Data profiling outputs added
- [x] Software documentation complete
- [x] Field list validated (resources/ukbb_field_list.txt)
- [x] R processing script ready (resources/process_phenotypes.R)
- [x] Shell script ready (src/extract_phenotypes.sh)
- [ ] Build applet on DNAnexus
- [ ] Run test extraction
- [ ] Organize outputs in storage

---

## Build and Deploy

### Step 1: Build Applet

From your local machine (requires `dx` CLI configured for UKBB RAP):

```bash
cd /Users/erikwestlund/code/parkukb_v2/jobs/02_extract_phenotype_data
dx build --destination /jobs/parkukb_v2_extract_phenotypes
```

**Expected Output**:
```
Building applet parkukb_v2_extract_phenotypes
Created applet applet-xxxxx (/jobs/parkukb_v2_extract_phenotypes)
```

**Note**: Save the applet ID (applet-xxxxx) for running the job.

### Step 2: Verify Build

```bash
dx describe /jobs/parkukb_v2_extract_phenotypes
```

Check:
- Version shows "2.0.1"
- Ubuntu 20.04 execDepends present
- Input/output specs correct

---

## Running the Job

### Required Input

You need your UK Biobank dataset or cohort ID:

```bash
# Format: project-xxx:record-yyy (record class, not database)
# The dataset must be a "record" class object of type "Dataset"
#
# To find your dataset:
# dx find data --class record --name "*.dataset" --brief
#
# Example: project-GJ123456:record-GJ123456abcd
DATASET_ID="your-dataset-id-here"
```

**Important**: The dataset_id must be a `record` class object (not `database`). Use `dx find data --class record` to locate your dataset record.

### Test Run (Recommended First)

Run with default parameters to test:

```bash
dx run /jobs/parkukb_v2_extract_phenotypes \
    -idataset_id="${DATASET_ID}" \
    --destination=/test_outputs/ \
    --name="test_phenotype_extraction_v2.0.1" \
    --yes
```

**Expected**:
- Runtime: 10-20 minutes
- Cost: ~£0.10-0.20
- Outputs: 7 files

### Production Run

For final production extraction:

```bash
dx run /jobs/parkukb_v2_extract_phenotypes \
    -idataset_id="${DATASET_ID}" \
    -ioutput_prefix="pd_phenotypes" \
      \
    --destination=/analysis_data/parkukb_v2/phenotypes/ \
    --name="prod_phenotype_extraction_v2.0.1" \
    --yes
```

**Parameters**:
- `dataset_id`: Your UKBB dataset ID (required)
- `output_prefix`: Prefix for output files (default: "pd_phenotypes")
- `field_list_file`: Optional custom field list (default: uses built-in list)

### Monitor Job

```bash
# Get job ID from previous command output
JOB_ID="job-xxxxx"

# Watch progress
dx watch ${JOB_ID}

# Check logs
dx log ${JOB_ID}
```

---

## Expected Outputs

### Output Files (7 total)

After job completes, verify all outputs:

```bash
dx ls /analysis_data/parkukb_v2/phenotypes/
```

Expected files:

1. **pd_phenotypes.csv** - Comprehensive phenotype data
   - All outcomes, covariates, demographics
   - ~488K rows × 50+ columns

2. **pd_phenotypes_plink.txt** - PLINK format for PRS
   - Columns: FID, IID, PD (0/1)
   - PRIMARY INPUT for jobs 06-09

3. **pd_phenotypes_incident_plink.txt** - Incident cases only
   - For sensitivity analyses
   - Post-enrollment diagnoses only

4. **pd_phenotypes_covariates.txt** - Covariates
   - Age, sex, BMI, smoking, ethnicity, biomarkers
   - For adjusted association analyses

5. **pd_phenotypes_summary.txt** - Quick summary
   - Case counts by definition
   - Sex distribution
   - Mean age statistics

6. **pd_phenotypes_data_profile.txt** - Comprehensive profile
   - Column inventory with types and missingness
   - Outcome distributions
   - Demographics stratified by PD status
   - Biomarker summaries
   - Data quality assessment

7. **pd_phenotypes_field_manifest.csv** - Field list
   - UK Biobank field IDs extracted
   - Audit trail

---

## Post-Run Validation

### 1. Check File Presence

```bash
# Should show 7 files
dx find data --path /analysis_data/parkukb_v2/phenotypes/ --brief | wc -l
```

### 2. Examine Summary Statistics

```bash
dx cat /analysis_data/parkukb_v2/phenotypes/pd_phenotypes_summary.txt
```

**Expected**:
- ~500-2000 PD cases (depends on cohort)
- ~488K total participants
- Sex ratio ~50/50 male/female
- Mean age ~58 years

### 3. Review Data Profile

```bash
dx cat /analysis_data/parkukb_v2/phenotypes/pd_phenotypes_data_profile.txt | less
```

**Check**:
- All outcome variables present (pd_status, pd_incident, pd_all_cause)
- Sex field shows proper 1/0 encoding (NOT "Male"/"Female" text)
- Biomarkers present are always present
- No unexpected missing data patterns

### 4. Verify PLINK Format

```bash
dx cat /analysis_data/parkukb_v2/phenotypes/pd_phenotypes_plink.txt | head
```

**Expected Format**:
```
FID IID PD
4155462 4155462 0
4155463 4155463 0
4155464 4155464 1
```

### 5. Check Sex Field Fix (v2.0.1)

Look at summary statistics - should show:
- Male (sex=1): XXX (XX%)
- Female (sex=0): XXX (XX%)

**NOT**:
- Male (sex=1): 0 (0%)  [This was the bug in v2.0.0]

---

## Troubleshooting

### Issue: Job Fails During Extraction

**Symptoms**: table-exporter job fails
**Causes**:
- Invalid dataset_id
- Missing field access permissions
- Network issues

**Fix**:
```bash
# Verify dataset exists and you have access
dx describe ${DATASET_ID}

# Check permissions
dx describe ${DATASET_ID} | grep "View"
```

### Issue: Sex Field Shows 0 Males/0 Females

**Symptoms**: Summary shows 0 count for both sexes
**Cause**: This was the v2.0.0 bug - should be fixed in v2.0.1
**Fix**: Ensure you're running v2.0.1 with the sex field conversion fix

### Issue: Missing Biomarkers

**Symptoms**: Biomarker columns empty or missing
**Cause**: May be expected - not all participants have biomarker measurements
**Check**: Review data_profile.txt to see completeness percentages

### Issue: Output Files Not in Expected Location

**Symptoms**: Files in job output but not in /analysis_data/
**Cause**: Job outputs default to job directory
**Fix**:
```bash
# List job outputs
dx ls job-xxxxx:

# Move to organized location
dx mv job-xxxxx:pd_phenotypes*.* /analysis_data/parkukb_v2/phenotypes/
```

---

## Cost Estimates

**Instance**: mem1_ssd1_v2_x16 (AWS eu-west-2)
**Runtime**: 10-20 minutes (depends on cohort size)
**Cost per run**: £0.10-0.25

**Total for pipeline**: 1 run only (Job 02 provides phenotypes for all downstream jobs)

---

## Next Steps After Job 02

1. **Review data_profile.txt** - Understand phenotype data
2. **Move to Job 03** - Curate gene/cell manifests and eQTL data
3. **Quality checks** - Validate PD definitions and case counts
4. **Document decisions** - Record any data cleaning choices

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.0.1 | 2025-01-25 | Fixed sex field encoding (character to numeric) |
| 2.0.0 | 2025-01-22 | Initial v2 implementation with data profiling |

---

## References

- Main documentation: `README.md`
- Software details: `docs/software.md`
- Known issues: `docs/issues.md`
- UKBB storage structure: `/docs/ukbb-storage-structure.md`
