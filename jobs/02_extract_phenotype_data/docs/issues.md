# Known Issues

## Issues from v1 (Addressed in v2)

### 1. Unclear Data Provenance - RESOLVED
- Issue: Legacy pipeline relied on manually copied phenotype tables with unclear provenance and field definitions
- Resolution: v2 implements fully automated extraction using table-exporter with documented field list and source parameters. Dataset ID tracked in data profile (v2.0.4+).

### 2. Undocumented Schema - RESOLVED
- Issue: Downstream scripts assumed a phenotype.txt artifact without documenting its schema or QC steps
- Resolution: v2 generates comprehensive data profile with column inventory, distributions, and quality assessment.

### 3. Missing Validation - RESOLVED
- Issue: No automated validation ensured participant inclusion/exclusion logic matched UKBB documentation
- Resolution: v2 implements explicit case definitions, automated QC checks, and FID/IID completeness validation (v2.0.4+).

## Issues Fixed During v2 Development

### 1. Sex Field Encoding - FIXED (v2.0.1/v2.0.2)
- Issue: UK Biobank table-exporter returns sex as character ("Male"/"Female") but code expected numeric
- Fix: Added character-to-numeric conversion using ifelse() (compatible with Ubuntu 20.04 data.table)
- Version: v2.0.2

### 2. ADO Field Mapping - FIXED (v2.0.3)
- Issue: Fields p42030-p42033 had dates and sources swapped, resulting in 0 ADO cases
- Root Cause: Field mapping reversed from v1 implementation
- Fix: Corrected mapping to match v1: p42030=all_cause_date, p42031=all_cause_source, p42032=pd_date, p42033=pd_source
- Result: Now correctly extracts 4,414 prevalent PD cases from ADO
- Version: v2.0.3

### 3. Acceptance Criteria Gaps - FIXED (v2.0.4)
- Issues identified by code audit:
  - Field manifest lacked UK Biobank field definitions
  - Dataset ID not persisted in outputs for provenance
  - Empty file validation not enforced
  - FID/IID completeness not validated before output
- Fixes:
  - Field manifest now includes field_id, field_name, description columns
  - Dataset ID passed to R script and included in data profile header
  - Shell script validates files have ≥2 lines (header + data)
  - R script asserts no missing FID/IID before writing PLINK/covariates files
- Version: v2.0.4

## Outstanding Items

None. All known issues resolved.

