# UK Biobank RAP Storage Structure

## Overview

This document defines the complete directory and file structure for the parkukb v2 GERS pipeline on the UK Biobank Research Analysis Platform (DNAnexus).

**Last Updated**: 2025-01-25
**Project**: parkukb_v2
**Platform**: DNAnexus UK Biobank RAP (AWS eu-west-2)

---

## Storage Organization Philosophy

### Output Location Strategy

DNAnexus jobs output files to the job's default output location. We organize these outputs into logical directories:

1. **Source Data** - UK Biobank provided data (read-only)
2. **Pipeline Data** - Our extracted/processed data organized by job
3. **Results** - Analysis results organized by method/job

---

## Directory Tree

```
/
├── Bulk/                                    [UK Biobank Managed - Read Only]
│   ├── Imputation/
│   │   └── UKB imputation from genotype/
│   │       ├── ukb_imp_chr{1-22}_v3.{bed,bim,fam}
│   │       └── ... (PLINK format genotypes, hg19, ~488K participants)
│   └── ... (other UKBB standard data)
│
├── jobs/                                    [DNAnexus Applets - Our Pipeline]
│   ├── parkukb_v2_extract_phenotypes        (Job 02)
│   ├── parkukb_v2_curate_manifests          (Job 03)
│   ├── parkukb_v2_extract_snps              (Job 04)
│   └── ... (other jobs as built)
│
└── analysis_data/                           [Pipeline Data - Our Working Directory]
    └── parkukb_v2/
        ├── phenotypes/                      [Job 02 Outputs]
        │   ├── pd_phenotypes.csv                      (comprehensive phenotypes)
        │   ├── pd_phenotypes_plink.txt                (PLINK format: FID IID PD)
        │   ├── pd_phenotypes_incident_plink.txt       (incident cases only)
        │   ├── pd_phenotypes_covariates.txt           (age, sex, BMI, etc.)
        │   ├── pd_phenotypes_summary.txt              (case counts, demographics)
        │   ├── pd_phenotypes_data_profile.txt         (comprehensive data profile)
        │   └── pd_phenotypes_field_manifest.csv       (UK Biobank fields extracted)
        │
        ├── manifests/                       [Job 03 Outputs - NOT YET IMPLEMENTED]
        │   ├── gene_manifest_v2.csv                      (gene list with coordinates)
        │   ├── cell_type_manifest_v2.csv                 (cell types with eQTL sources)
        │   └── gene_cell_matrix_v2.csv                   (all combinations to process)
        │
        ├── eqtl_data/                       [Job 03 Inputs/Outputs - NOT YET IMPLEMENTED]
        │   ├── source/
        │   │   ├── onek1k/                               (immune cell eQTLs, hg19)
        │   │   └── psychencode/                          (brain cell eQTLs, hg38 - needs liftover)
        │   └── harmonized/
        │       └── {cell_type}/{gene}_eqtl_hg19.tsv      (harmonized to hg19)
        │
        ├── genotypes/                       [Job 04 Outputs - NOT YET IMPLEMENTED]
        │   └── by_gene/
        │       └── {gene}/
        │           ├── {gene}_variants.txt               (SNP list for extraction)
        │           ├── {gene}_genotypes.{bed,bim,fam}    (extracted PLINK files)
        │           └── {gene}_extraction_log.txt         (QC metrics)
        │
        ├── weights/                         [Job 05 Outputs - NOT YET IMPLEMENTED]
        │   └── {cell_type}/
        │       └── {gene}/
        │           ├── {gene}_{cell}_weights.txt         (formatted for PRS method)
        │           └── {gene}_{cell}_weight_qc.txt       (allele harmonization QC)
        │
        ├── prs_scores/                      [Jobs 06-09 Outputs - NOT YET IMPLEMENTED]
        │   ├── prsice2/
        │   │   └── {cell_type}/
        │   │       └── {gene}/
        │   │           ├── {gene}_{cell}.all_score       (individual PRS scores)
        │   │           ├── {gene}_{cell}.log             (variant matching log)
        │   │           └── {gene}_{cell}_summary.txt     (metadata)
        │   │
        │   ├── ldpred2/
        │   │   └── ... (same structure)
        │   │
        │   ├── lassosum/
        │   │   └── ... (same structure)
        │   │
        │   └── prscs/
        │       └── ... (same structure)
        │
        ├── validation/                      [Job 10 Outputs - NOT YET IMPLEMENTED]
        │   ├── qc_reports/
        │   │   └── {method}/
        │   │       ├── variant_matching_summary.csv      (SNP counts per gene-cell)
        │   │       ├── score_distributions.pdf           (QC plots)
        │   │       └── outlier_detection.csv             (flagged results)
        │   │
        │   └── cross_method/                            [Job 11 Outputs]
        │       ├── method_correlations.csv               (Spearman r between methods)
        │       ├── concordance_plots.pdf                 (scatter plots)
        │       └── method_comparison_report.html         (comprehensive report)
        │
        └── results/                         [Job 12 Outputs - NOT YET IMPLEMENTED]
            ├── associations/
            │   ├── pd_associations_by_gene.csv           (gene-level associations with PD)
            │   ├── pd_associations_by_cell.csv           (cell-type-level patterns)
            │   └── manhattan_plots.pdf                   (visualization)
            │
            └── final_reports/
                ├── gers_pipeline_summary.html            (executive summary)
                ├── method_performance.html               (validation results)
                └── biological_findings.html              (scientific interpretation)
```

---

## Key File Descriptions

### Job 02 Outputs (Phenotype Data)

**Location**: `/analysis_data/parkukb_v2/phenotypes/`

| File | Description | Format | Use Case |
|------|-------------|--------|----------|
| `pd_phenotypes.csv` | Comprehensive phenotype file | CSV | Source of truth, exploration |
| `pd_phenotypes_plink.txt` | PLINK phenotype (FID, IID, PD) | Tab-delimited | Input to PRS jobs 06-09 |
| `pd_phenotypes_incident_plink.txt` | Incident PD cases only | Tab-delimited | Sensitivity analyses |
| `pd_phenotypes_covariates.txt` | Covariates for adjustment | Tab-delimited | Input to association analyses |
| `pd_phenotypes_summary.txt` | Summary statistics | Text | Quick QC check |
| `pd_phenotypes_data_profile.txt` | Comprehensive data profile | Text | Detailed data understanding |
| `pd_phenotypes_field_manifest.csv` | UK Biobank fields extracted | CSV | Documentation/audit trail |

**Primary Input for Downstream**: `pd_phenotypes_plink.txt`

---

## Source Data References

### UK Biobank Genotypes

**Path**: `/Bulk/Imputation/UKB imputation from genotype/`
**Format**: PLINK BED format (binary)
**Genome Build**: hg19 (GRCh37)
**Participants**: ~488,000
**Chromosomes**: 22 autosomes
**File Pattern**: `ukb_imp_chr{1-22}_v3.{bed,bim,fam}`

**Critical Notes**:
- Native hg19 coordinates (DO NOT liftover)
- High-quality imputed variants (info score filtering recommended)
- Split by chromosome for efficient processing
- All jobs 04-09 reference these files

### UK Biobank Datasets

**Path**: Varies by project
**Access**: Via `dataset_id` parameter (e.g., `project-xxx:dataset-yyy`)
**Extraction Method**: DNAnexus `table-exporter` app
**Fields**: Defined in `jobs/02_extract_phenotype_data/resources/ukbb_field_list.txt`

**Job 02 Field List** (45 fields):
- Demographics: p31 (sex), p34/p52 (birth), p21003_i0 (age), p200/p21000_i0 (ethnicity)
- PD Outcomes: p42030/p42031 (PD date), p42032/p42033 (all-cause PD)
- Health: p21001_i0 (BMI), p20116_i0 (smoking), p1558_i0 (alcohol), p1498_i0 (coffee)
- Biomarkers: p30690_i0 (cholesterol), p30750_i0 (HbA1c), p30760_i0 (HDL), etc.

---

## Coordinate Systems (CRITICAL)

### Genome Builds Used

| Data Type | Build | Source | Notes |
|-----------|-------|--------|-------|
| UKBB Genotypes | hg19 | UK Biobank | Native format - DO NOT convert |
| OneK1K eQTLs | hg19 | OneK1K Consortium | Matches UKBB directly |
| PsychENCODE eQTLs | hg38 | PsychENCODE | Requires liftover to hg19 |

### v1 Coordinate System Bug

**Issue**: v1 pipeline used hg38 eQTL data with hg19 genotypes
**Result**: 0% variant matching
**Fix**: v2 harmonizes all eQTL data to hg19 in Job 03
**Documentation**: See `docs/issues/v1-issues.md`

---

## Data Flow Between Jobs

```
Job 02 (Phenotypes)
  ↓ pd_phenotypes_plink.txt
  ↓
Jobs 06-09 (PRS Methods) ← Job 04 (Genotypes) ← Job 03 (Manifests)
  ↓                          ↑
  ↓                          ↓
  ↓                       Job 05 (Weights)
  ↓
Job 10 (Validation)
  ↓
Job 11 (Cross-Method QC)
  ↓
Job 12 (Association Analysis)
```

---

## File Naming Conventions

### Standard Pattern

`{prefix}_{descriptor}.{extension}`

**Examples**:
- Gene-cell combination: `LRRK2_cd4nc.all_score`
- Method-specific: `prsice2_LRRK2_cd4nc_summary.txt`
- QC outputs: `{gene}_{cell}_weight_qc.txt`

### Prefixes by Job

| Job | Prefix | Example |
|-----|--------|---------|
| 02 | `pd_phenotypes` | `pd_phenotypes_plink.txt` |
| 03 | `gene_manifest_v2`, `cell_type_manifest_v2` | `gene_manifest_v2.csv` |
| 04 | `{gene}` | `LRRK2_variants.txt` |
| 05 | `{gene}_{cell}` | `LRRK2_cd4nc_weights.txt` |
| 06-09 | `{gene}_{cell}` | `LRRK2_cd4nc.all_score` |

---

## Storage Best Practices

### 1. Output Organization

- Use job-specific subdirectories under `/analysis_data/parkukb_v2/`
- Group by processing stage (phenotypes, genotypes, weights, scores)
- Use consistent naming conventions for discoverability

### 2. File Management

- Always specify output destinations in job runs
- Use `dx mv` to reorganize outputs after job completion
- Tag important files with metadata (`dx tag`)
- Use `dx describe` to document file provenance

### 3. Cost Optimization

- Delete intermediate files after validation
- Compress large text files (e.g., genotype lists)
- Archive production results to cold storage
- Use `dx find data --state closed` to identify old files

### 4. Documentation

- Include README.txt in each output directory
- Log job IDs and parameters in summary files
- Maintain audit trail of data transformations
- Document coordinate systems in metadata

---

## Example DNAnexus Commands

### Navigate Storage

```bash
# List project root
dx ls /

# Check phenotype outputs
dx ls /analysis_data/parkukb_v2/phenotypes/

# Find all PRS score files
dx find data --name "*.all_score" --path /analysis_data/parkukb_v2/prs_scores/
```

### File Operations

```bash
# Download phenotype file (from UKBB workstation only)
dx download /analysis_data/parkukb_v2/phenotypes/pd_phenotypes_plink.txt

# Move job outputs to organized location
dx mv job-xxxxx:pd_phenotypes.csv /analysis_data/parkukb_v2/phenotypes/

# Create directory structure
dx mkdir -p /analysis_data/parkukb_v2/phenotypes
```

### Monitoring

```bash
# Check job outputs
dx ls job-xxxxx:

# Describe file metadata
dx describe /analysis_data/parkukb_v2/phenotypes/pd_phenotypes_plink.txt

# List files by modification time
dx find data --path /analysis_data/parkukb_v2/ --brief | head -20
```

---

## Security and Access

### Data Classification

| Level | Location | Access | Download Policy |
|-------|----------|--------|-----------------|
| Raw UKBB Data | `/Bulk/` | Read-only | NEVER download locally |
| Phenotype Data | `/analysis_data/parkukb_v2/phenotypes/` | Project team | UKBB workstation only |
| PRS Scores | `/analysis_data/parkukb_v2/prs_scores/` | Project team | UKBB workstation only |
| Summary Stats | `/analysis_data/parkukb_v2/results/` | Project team | Review before download |

### Environment Detection

**Safe Locations**:
- DNAnexus batch jobs (`/home/dnanexus`)
- UKBB RStudio Workbench (`/home/rstudio`)
- UKBB JupyterLab

**Unsafe Locations** (DO NOT download individual-level data):
- Local laptops (`/Users/`, `/home/username/` on personal machines)
- Non-UKBB cloud instances

---

## Change Log

| Date | Version | Change | Author |
|------|---------|--------|--------|
| 2025-01-25 | 1.0 | Initial UKBB storage structure documentation | EW |

---

## References

- UK Biobank RAP Documentation: https://dnanexus.gitbook.io/uk-biobank-rap/
- DNAnexus CLI Reference: https://documentation.dnanexus.com/user/helpstrings-of-sdk-command-line-utilities
- v1 Pipeline Storage: `/Users/erikwestlund/code/parkukb/docs/current/CLAUDE.md`
