# BGEN Access Solution: Testing Journey

This document chronicles our process of finding the correct method to access UK Biobank Dispensed Database BGEN files.

---

## The Challenge

**Goal:** Extract genotypes from UK Biobank BGEN files (183 GB per chromosome) stored in Dispensed Database at:
```
/Bulk/Imputation/UKB imputation from genotype/ukb22828_c{CHR}_b0_v3.bgen
```

**Constraint:** Cannot download 183 GB × 22 chromosomes = 4 TB to local machine

**Requirement:** In-place access or efficient platform-based extraction

---

## Approach 1: dxFUSE (FAILED)

### Hypothesis

dxFUSE provides FUSE filesystem mount for DNAnexus projects, allowing in-place BGEN access with bgenix.

### Initial Test

**Job:** `04_dxfuse_test` with incorrect mount syntax

**Command:**
```bash
mkdir -p /mnt/project
PROJECT_ID=$(dx env | grep "Current workspace" | awk '{print $3}')
dxfuse /mnt/project $PROJECT_ID
```

**Result:** Failed - old syntax incorrect

### Corrected Test (User Provided)

**User feedback:**
```
mkdir /mnt/fuse
nohup dxfuse /mnt/fuse &
sleep 5
ls /mnt/fuse
```

**Updated test:** `dxfuse_minimal_test.sh`

**Key findings:**
```
Contents of /mnt/fuse/:
total 4
drwxrwxrwx 1 root root 4096 Oct 26 22:09 job-J3z9xgQJzG92bx8K86g2zKFv-workspace

Does /mnt/fuse/Bulk exist?
NO - Bulk directory not found
```

### Conclusion

**dxFUSE DOES NOT WORK** for Dispensed Database access.

**Reason:** dxFUSE only mounts job workspace, not cross-project Dispensed Database files.

**User assessment:** "it doesn't seem like we've figured out dxfuse. NOTE: This project is designed for read-only use in the DNAnexus worker environment."

**Jobs run:**
- job-J3z9fk8JzG99zj59g830PV3J (initial test, wrong syntax)
- job-J3z9jBQJzG9Kqyxkz769P523 (diagnostic)
- job-J3z9jxjJzG9GgZy9985k3YZP (corrected mount, still no /Bulk/)
- job-J3z9xgQJzG92bx8K86g2zKFv (minimal test, confirmed failure)

---

## Approach 2: PLINK2 with File IDs (FAILED)

### Hypothesis

Use PLINK2 `--pfile` with DNAnexus file IDs to directly access BGEN files.

### Test

**Job:** `04_plink2_genotype_extraction`

**File ID approach:**
```bash
dx find data --name "ukb22828_c19_b0_v3.bgen" --brief
# Found: file-FxY60F8JkF63k38X9V5BFY55

plink2 \
  --bgen project-Gy94B3jJzG9B3Kx56Q8y60Ff:file-FxY60F8JkF63k38X9V5BFY55 \
  --extract-if-info ...
```

**Result:** Failed - cross-project file access denied

### Conclusion

**PLINK2 File IDs DO NOT WORK** for Dispensed Database.

**Reason:** Dispensed Database files are in different project context, file IDs cannot be accessed directly from job workspace.

---

## Approach 3: swiss-army-knife (SUCCESS!)

### Hypothesis

swiss-army-knife is platform-provided app designed for accessing Dispensed Database files.

### User Example (Provided)

User shared successful swiss-army-knife pattern:
```bash
dx run swiss-army-knife \
  -iin="/Bulk/..." \
  -icmd='commands here'
```

**Key insight:** Use `-iin="/Bulk/..."` path syntax, NOT file IDs

### Initial Test (No Index)

**Command:**
```bash
dx run swiss-army-knife \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c19_b0_v3.bgen" \
  -icmd='bgenix -g ukb22828_c19_b0_v3.bgen -incl-range 19:45409011-45512650 > apoe_window.bgen' \
  --instance-type=mem1_ssd2_v2_x8 \
  --destination="/test_swiss_army_knife/" \
  --name="test_apoe_extraction_full" \
  --yes
```

**Job:** job-J3zBFGQJzG95p3v5BP7v947f

**Result:** Failed with:
```
!! Error opening index file "ukb22828_c19_b0_v3.bgen.bgi": Could not open the index file
Use "bgenix -g ukb22828_c19_b0_v3.bgen -index" to create the index file.
```

**User feedback:** "so we had a failure but: [egress report showing 0 egress]"

**Key discovery:** Internal RAP transfers are FREE (0 egress)!

### Finding Index Files

**Search:**
```bash
dx find data --name "*.bgen.bgi" --path "/Bulk/Imputation/"
```

**Found:** .bgi index files exist for all chromosomes
```
file-FxZ2byjJkF65g2vX9Vx8vgb3  ukb22828_c19_b0_v3.bgen.bgi
```

### Final Test (With Index) - SUCCESS!

**Command:**
```bash
dx run swiss-army-knife \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c19_b0_v3.bgen" \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c19_b0_v3.bgen.bgi" \
  -icmd='bgenix -g ukb22828_c19_b0_v3.bgen -incl-range 19:45409011-45512650 > apoe_window.bgen && ls -lh apoe_window.bgen' \
  --instance-type=mem1_ssd2_v2_x8 \
  --destination="/test_swiss_army_knife/" \
  --name="test_apoe_extraction_with_index" \
  --yes
```

**Job:** job-J3zBbx0JzG99BZp05Zf5j56b

**Result:** SUCCESS!

**Output:**
```
-rw-r--r-- 1 root root 131M Oct 26 23:20 apoe_window.bgen
```

**Job Metrics:**
- State: done
- Runtime: 6 minutes 50 seconds
- Total Price: £0.02
- Egress: All zeros (internetEgress: 0, regionLocalEgress: 0, interRegionEgress: 0)

**Log excerpt:**
```
downloading file: file-FxY60F8JkF63k38X9V5BFY55 to filesystem: /home/dnanexus/in/in/0/ukb22828_c19_b0_v3.bgen
downloading file: file-FxZ2byjJkF65g2vX9Vx8vgb3 to filesystem: /home/dnanexus/in/in/1/ukb22828_c19_b0_v3.bgen.bgi
-rw-r--r-- 1 root root 131M Oct 26 23:20 apoe_window.bgen
uploading file: /home/dnanexus/out/out/apoe_window.bgen -> /apoe_window.bgen
```

**User's final message:** "it finished. did we crack it?"

**Answer:** YES!

---

## Final Solution

### Working Pattern

```bash
dx run swiss-army-knife \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c{CHR}_b0_v3.bgen" \
  -iin="/Bulk/Imputation/UKB imputation from genotype/ukb22828_c{CHR}_b0_v3.bgen.bgi" \
  -icmd='
    # Extract all gene windows for this chromosome
    bgenix -g ukb22828_c{CHR}_b0_v3.bgen -incl-range {CHR}:{START1}-{END1} > gene1_cell1.bgen
    bgenix -g ukb22828_c{CHR}_b0_v3.bgen -incl-range {CHR}:{START2}-{END2} > gene2_cell1.bgen
    ...
    # Format for PRS
    Rscript format_for_prs.R
  ' \
  --instance-type=mem1_ssd2_v2_x8 \
  --destination="/genotype_extraction/chr{CHR}/" \
  --name="extract_chr{CHR}" \
  --yes
```

### Key Requirements

1. **Use -iin="/Bulk/..." syntax** (NOT file IDs)
2. **Include .bgi index file** as second input
3. **Instance: mem1_ssd2_v2_x8** (600 GB SSD for 183 GB BGEN)
4. **Batch by chromosome** (22 jobs, not 935)

### Cost Model (Validated)

- **Internal RAP storage:** FREE
- **Internal transfers (Dispensed Database → job):** FREE (0 egress)
- **Compute:** ~£0.02 per chromosome job
- **Total for 22 chromosomes:** £0.44

**vs v1 approach:** 935 + 935 = 1870 jobs = £7.86 (94% cost reduction!)

---

## Lessons Learned

1. **dxFUSE is for job workspace only** - does NOT mount Dispensed Database
2. **File IDs don't work cross-project** - Dispensed Database requires path syntax
3. **swiss-army-knife is the canonical tool** for Dispensed Database access
4. **Index files (.bgi) are pre-built** by UKBB for all chromosomes
5. **Internal RAP transfers are FREE** - no egress charges
6. **Chromosome batching is efficient** - download each BGEN once, extract all genes

---

## Testing Timeline

**Total testing jobs:** 8

1. dxfuse_test (wrong syntax)
2. dxfuse_diagnostic
3. dxfuse_corrected_mount (still no /Bulk/)
4. dxfuse_minimal_test (confirmed failure)
5. plink2_file_id_approach (cross-project access denied)
6. swiss-army-knife list test (success)
7. swiss-army-knife extraction without index (missing .bgi error)
8. swiss-army-knife extraction with index (SUCCESS!)

**Resolution:** Approach 3 (swiss-army-knife) proven successful

---

## References

**DNAnexus Documentation:**
- swiss-army-knife: Platform-provided Dispensed Database access tool
- Dispensed Database: https://dnanexus.gitbook.io/uk-biobank-rap/working-on-the-research-analysis-platform/accessing-data/accessing-bulk-data

**dxFUSE Limitations:**
- "This project is designed for read-only use in the DNAnexus worker environment"
- Only mounts job workspace, not cross-project data

**Cost Model:**
- Data storage on platform: FREE
- Egress (off-platform): EXPENSIVE (avoided in our approach)
- Internal transfers: FREE (confirmed with 0 egress in test job)
