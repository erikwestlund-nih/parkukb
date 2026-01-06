# Deployment Status - parkukb_v2

**Last Updated**: 2025-10-29
**Current Phase**: Container v2.3 deployed; redeploy scoring jobs

---

## Summary

Container v2.2 is built, smoke-tested, and published to GHCR. Jobs 03–10 should now be redeployed using this tag. Job 02 (Extract Phenotype Data) v2.0.1 remains ready for RAP deployment using the platform-managed Ubuntu base.

---

## Completed Items

### 1. Container v2.3 - DEPLOYED
- Status: Built and pushed to ghcr.io/jhbiostatcenter/parkukb-analysis:2.3
- Added: bundled PRSice2 binaries, clump flag fix, dependency refresh
- Use: Jobs 03-12 (genomic analysis)
- Location: `jobs/01_create_analysis_container/`

### 2. Job 02 v2.0.1 - READY FOR DEPLOYMENT
- Status: Code complete, documented, ready to build on DNAnexus
- Fixed: Sex field encoding bug (character to numeric conversion)
- Added: Comprehensive data profiling output
- Documented: Why it uses UKBB Ubuntu 20.04 instead of custom container
- Location: `jobs/02_extract_phenotype_data/`

### 3. Documentation - COMPLETE
- `docs/ukbb-storage-structure.md` - Complete UKBB RAP storage tree
- `jobs/02_extract_phenotype_data/DEPLOY.md` - Deployment guide
- `jobs/02_extract_phenotype_data/docs/software.md` - Software rationale
- `jobs/02_extract_phenotype_data/docs/issues.md` - Known issues (all resolved)
- `scripts/README.md` - Build workflow documentation

### 4. Deployment Tools - READY
- `scripts/deploy-job-02.sh` - Automated deployment script
- Validates dx CLI configuration
- Builds and deploys to `/jobs/parkukb_v2_extract_phenotypes`
- Shows next steps after successful build

---

## Next Steps

### Step 1: Commit Current Work

Uncommitted changes:
```
M  jobs/02_extract_phenotype_data/docs/issues.md
M  jobs/02_extract_phenotype_data/docs/software.md
M  jobs/02_extract_phenotype_data/dxapp.json
M  scripts/README.md
??  docs/deployment-status.md
??  docs/ukbb-storage-structure.md
??  jobs/02_extract_phenotype_data/DEPLOY.md
??  scripts/deploy-job-02.sh
```

Suggested commit:
```bash
git add -A
git commit -m "feat: job 02 v2.0.1 ready for deployment

- Fixed sex field encoding bug (character to numeric)
- Added comprehensive data profiling output
- Documented UKBB storage structure
- Created deployment guide and automated deployment script
- Documented software rationale (uses UKBB Ubuntu, not custom container)"
```

### Step 2: Deploy Job 02 to UKBB RAP

From local machine with dx CLI configured:

```bash
# Quick deploy
./scripts/deploy-job-02.sh

# Or manual build
cd jobs/02_extract_phenotype_data
dx build --destination /jobs/parkukb_v2_extract_phenotypes
```

Expected output: applet-xxxxx at `/jobs/parkukb_v2_extract_phenotypes`

### Step 3: Run Test Extraction

On UKBB RAP (requires your dataset ID):

```bash
# Set your dataset ID
DATASET_ID="project-xxx:dataset-yyy"

# Run test extraction
dx run /jobs/parkukb_v2_extract_phenotypes \
    -idataset_id="${DATASET_ID}" \
    --destination=/test_outputs/ \
    --name="test_phenotype_extraction_v2.0.1" \
    --yes

# Monitor
dx watch job-xxxxx
```

### Step 4: Validate Test Outputs

Check all 7 expected output files:

```bash
# List outputs
dx ls /test_outputs/

# Review summary statistics
dx cat /test_outputs/pd_phenotypes_summary.txt

# Review comprehensive data profile
dx cat /test_outputs/pd_phenotypes_data_profile.txt
```

**Critical Validation**:
- Sex field shows proper counts (NOT 0 male/0 female)
- All 7 output files present
- Case counts reasonable (~500-2000 PD cases)
- PLINK format correct (FID, IID, PD columns)

### Step 5: Run Production Extraction

After test passes:

```bash
dx run /jobs/parkukb_v2_extract_phenotypes \
    -idataset_id="${DATASET_ID}" \
    -ioutput_prefix="pd_phenotypes" \
      \
    --destination=/analysis_data/parkukb_v2/phenotypes/ \
    --name="prod_phenotype_extraction_v2.0.1" \
    --yes
```

This creates phenotype data in the organized location per `docs/ukbb-storage-structure.md`.

### Step 6: Move to Job 03

After Job 02 production run succeeds:

**Goal**: Curate gene/cell manifests and harmonize eQTL data

**Tasks**:
1. Create gene manifest (drug target genes with coordinates)
2. Create cell type manifest (immune + brain cells)
3. Generate gene-cell matrix (~80 genes × 11-18 cells)
4. Harmonize eQTL data to hg19 (critical for variant matching)
5. Implement quality checks for coordinate systems
6. Create data profiling/QC notebook using Quarto

**Dependencies**:
- Container v2.1 (has Quarto) - DONE
- Phenotype data from Job 02 - PENDING

**Documentation**:
- `jobs/03_curate_target_manifests/docs/science.md` exists
- Need to develop implementation plan

---

## Key Files and Locations

### Local (Development)
- `/Users/erikwestlund/code/parkukb_v2/` - Project root
- `jobs/02_extract_phenotype_data/` - Job 02 source
- `jobs/03_curate_target_manifests/` - Next job to implement
- `docs/ukbb-storage-structure.md` - Storage map

### UKBB RAP (Production)
- `/jobs/parkukb_v2_extract_phenotypes` - Job 02 applet (after deployment)
- `/analysis_data/parkukb_v2/phenotypes/` - Job 02 outputs (after run)
- `/Bulk/Imputation/UKB imputation from genotype/` - UKBB genotypes (hg19)

---

## Cost Estimates

### Job 02 (One-time extraction)
- Test run: ~£0.10-0.15
- Production run: ~£0.10-0.25
- **Total**: ~£0.25-0.40

### Full Pipeline (Estimated)
- Job 02: £0.25
- Jobs 03-05: £5-10 (data preparation)
- Jobs 06-09: £14-16 (4 PRS methods × ~870 gene-cell combinations)
- Jobs 10-12: £2-5 (validation and analysis)
- **Total Pipeline**: ~£21-31

---

## Critical Notes

### Coordinate System Awareness
- UKBB genotypes: hg19 (DO NOT convert)
- OneK1K eQTLs: hg19 (matches UKBB)
- PsychENCODE eQTLs: hg38 (needs liftover to hg19 in Job 03)
- v1 bug: Used hg38 with hg19 = 0% variant matching

### Platform Constraints
- Individual-level data NEVER downloaded to local machine
- All genotype processing on UKBB RAP only
- Use environment detection in scripts
- Job 02 uses UKBB Ubuntu 20.04, Jobs 03-12 use custom container

### Data Profiling Strategy
- Job 02: Exports comprehensive data profile (can review without downloading data)
- Job 03: Will use Quarto notebooks for interactive QC
- Enables quality checks before committing to expensive PRS calculations

---

## Questions Before Proceeding

Before deploying Job 02:

1. Do you have your UK Biobank dataset ID ready?
2. Do you have dx CLI configured for UKBB RAP?
3. Do you want to run test extraction first or go straight to production?
4. Any specific QC metrics you want to see in the data profile?

Before moving to Job 03:

1. Which cell types? 11 immune only (OneK1K) or 11 immune + 7 brain (mixed)?
2. Gene list finalized? v1 used ~80 PD drug target genes
3. Coordinate system verification approach?
4. Should Job 03 be notebook-based QC or full DNAnexus applet?

---

## References

- Job 02 deployment: `jobs/02_extract_phenotype_data/DEPLOY.md`
- UKBB storage: `docs/ukbb-storage-structure.md`
- Container build: `jobs/01_create_analysis_container/README.md`
- v1 lessons learned: `docs/issues/v1-issues.md`
- Framework cheatsheet: `framework-cheatsheet.md`
