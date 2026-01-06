# Reference Project vs parkukb_v2 - Comparison Framework

**Date**: October 22, 2025  
**Purpose**: Guide for adapting reference project patterns to parkukb_v2

---

## Key Reference Project Characteristics

### 1. PROJECT STRUCTURE
- NOT a Framework R project (despite R files)
- Genomic analysis pipeline for DNAnexus platform
- Directory-based organization with clear separation
- 25 GB project with 24 GB in data/

### 2. CONFIGURATION APPROACH
- **No config.yml** - Configuration embedded in:
  - Shell scripts (pipeline parameters)
  - R files (constants.R with method defaults)
  - DNAnexus dxapp.json (job definitions)
  - Environment variables (.env)
- **Environment file**: .env with secrets and metadata
- **No YAML configuration** - All hardcoded or script-based

### 3. CUSTOM FUNCTIONS
- R/utils.R - Minimal utility functions
- R/data_extraction.R - UKBB variable generation
- R/gers/ - Specialized genomic utilities
  - constants.R - Method parameters
  - bigsnpr_utils.R - Genotype processing
  - file_io.R - Data I/O
- Heavy use of data.table, bigsnpr, bigstatsr

### 4. PIPELINE ARCHITECTURE
- Shell scripts (not R markdown)
- DNAnexus applets (dxapp.json)
- Docker containers for method consistency
- 36 numbered pipeline stages (01-12_*.sh)
- Batch job submission and monitoring

### 5. DOCUMENTATION STYLE
- 50+ markdown files (extensive)
- Decision trees and flowcharts
- Inline examples and commands
- Status tracking documents
- Session logs with timestamps
- No Quarto/RMarkdown notebooks for main workflow

### 6. DATA ORGANIZATION
- data/dictionaries/ - Metadata (UKBB data dictionary)
- data/eqtl/ - Expression QTL data
- data/gers/ - Gene-specific processed data
- data/raw/, data/processed/ - Standard data flow
- No Framework-style separation

### 7. PRODUCTION PATTERNS
- Small test runs before full production
- Cost-aware design (£ tracking)
- Gene-cell combination matrix approach
- Cross-method validation
- Output naming conventions: {GENE}_{CELL}_{METHOD}.{EXT}

### 8. VALIDATION APPROACH
- Test subset (3 genes × 3 cells = 9 jobs)
- Cross-method correlation analysis
- Overlap matrices
- Result sampling and inspection
- Batch-wise progress tracking

### 9. SPECIAL CONSIDERATIONS
- hg19 vs hg38 coordinate handling (critical)
- PLINK format genotype processing
- eQTL summary statistics formatting
- DNAnexus platform-specific constraints
- No data downloads to local machines

### 10. DOCUMENTATION PHILOSOPHY
- Multiple entry points (START_HERE.md)
- Decision trees for workflow choices
- Quick reference guides
- Comprehensive status documents
- Code review guidelines

---

## What parkukb_v2 Should Preserve

### Essential Patterns
1. **Gene-cell combination matrix** - Core data structure
2. **Multi-method validation** - 4 methods for robustness
3. **Test-then-produce workflow** - Validation before scaling
4. **Cost tracking** - Budget awareness
5. **DNAnexus integration** - Platform compatibility
6. **Coordinate system awareness** - hg19 vs hg38 handling

### Documentation Practices
1. **Multiple entry points** - START_HERE for navigation
2. **Decision trees** - Guide workflow choices
3. **Command references** - Quick action guides
4. **Status tracking** - Current state documentation
5. **Session logs** - Timestamped work records
6. **Examples** - Real command examples

### Code Organization
1. **Separation of methods** - One job per method
2. **Shared utilities** - Common functions library
3. **Constants file** - Method parameters
4. **Pipeline stages** - Numbered scripts
5. **Output naming** - Consistent conventions

---

## What parkukb_v2 Could Improve Upon

### Configuration Management
- Could add YAML config file for easier parameter changes
- Could use Framework's config() function pattern
- Could separate concerns better (parameters vs execution)

### Notebook-Based Workflow
- Could add Quarto notebooks for analysis
- Could integrate with Framework's make_notebook()
- Could provide more interactive documentation

### Data Structure
- Could use Framework's data catalog approach
- Could implement data integrity tracking
- Could use Framework's caching system

### Modularity
- Could separate method implementations more
- Could create reusable job templates
- Could standardize input/output interfaces

### Testing Infrastructure
- Could add automated test suites
- Could implement continuous validation
- Could create test data packages

---

## Files to Reference First

### 1. Understanding the Project
- `/Users/erikwestlund/code/parkukb/docs/current/CLAUDE.md` (9.7 KB)
- `/Users/erikwestlund/code/parkukb/START_HERE.md` (251 lines)
- `/Users/erikwestlund/code/parkukb/COMPLETE_WORKFLOW_SUMMARY.md` (415 lines)

### 2. Understanding the Methods
- `/Users/erikwestlund/code/parkukb/jobs/gers/README.md` (235 lines)
- `/Users/erikwestlund/code/parkukb/R/gers/constants.R` (Method defaults)
- `/Users/erikwestlund/code/parkukb/ALL_FOUR_METHODS_SUMMARY.md` (415 lines)

### 3. Understanding the Pipeline
- `/Users/erikwestlund/code/parkukb/pipeline/09_full_prsice_production.sh` (Template)
- `/Users/erikwestlund/code/parkukb/scripts/gers/run_gers_pipeline.sh` (Orchestration)
- `/Users/erikwestlund/code/parkukb/jobs/gers/prsice/dxapp.json` (Job definition)

### 4. Understanding the Data
- `/Users/erikwestlund/code/parkukb/data/dictionaries/` (Metadata)
- `/Users/erikwestlund/code/parkukb/R/gers/file_io.R` (Data I/O functions)
- `/Users/erikwestlund/code/parkukb/R/gers/bigsnpr_utils.R` (Genotype processing)

### 5. Understanding Validation
- `/Users/erikwestlund/code/parkukb/scripts/compare_test_methods.R` (Cross-method)
- `/Users/erikwestlund/code/parkukb/EXTRACT_TEST_RESULTS.md` (Extraction guide)
- `/Users/erikwestlund/code/parkukb/validation_results/` (Sample results)

---

## Key Metrics & Scale

### Production Volume
- ~80 genes
- 11 immune cell types
- 869-935 gene-cell combinations
- 4 PRS methods (can run separately)
- ~3,500+ total jobs at full scale

### Cost Profile
- £3.50 per method for ~870 jobs
- £0.0039-0.0045 per job (2 minutes)
- £14-16 for complete 4-method production
- Test run: £1.35 for 3 genes × 3 cells × 3 methods

### Timeline
- Test run: 15-30 minutes
- Full production: 4-8 hours
- Can be parallelized or sequential

### Output
- Multiple files per combination
  - .all_score (PRS scores)
  - .log (execution details)
  - _summary.txt (metadata)
- Comparable output formats across methods

---

## Integration Decisions for parkukb_v2

### Should Adopt From parkukb
1. Gene-cell matrix organization
2. DNAnexus applet structure
3. Multi-method validation strategy
4. Test-before-production workflow
5. Cost tracking and monitoring
6. Comprehensive documentation approach
7. Shell script-based pipelines
8. Constants file for method parameters

### Could Be Different in parkukb_v2
1. Add Framework config.yml for parameters
2. Include Quarto notebooks for analysis
3. Implement Framework's caching system
4. Use data catalog approach
5. Add R-based job submission
6. Create more modular function library
7. Integrate with Framework's scaffolding
8. Add automated testing framework

### Must Preserve
1. Coordinate system awareness (hg19/hg38)
2. Output naming conventions
3. Platform security constraints
4. Gene-cell combination approach
5. Cross-method comparison capability
6. Cost-aware design
7. Validation infrastructure

---

## Quick Navigation

### To Understand...
- **The current state**: Read `/Users/erikwestlund/code/parkukb/docs/current/CLAUDE.md`
- **How to use it**: Read `/Users/erikwestlund/code/parkukb/START_HERE.md`
- **The methods**: Read `/Users/erikwestlund/code/parkukb/jobs/gers/README.md`
- **The pipeline**: Check `/Users/erikwestlund/code/parkukb/pipeline/09_full_prsice_production.sh`
- **The results**: Check `/Users/erikwestlund/code/parkukb/validation_results/`
- **Production metrics**: Read `/Users/erikwestlund/code/parkukb/PRODUCTION_COMPLETE.md`

---

## Summary

The reference parkukb project provides an excellent template for:
1. Genomic analysis workflow organization
2. Multi-method validation strategies
3. DNAnexus platform integration
4. Large-scale batch processing
5. Comprehensive documentation practices
6. Cost-aware pipeline design

parkukb_v2 can adopt these patterns while potentially improving:
1. Configuration management (add YAML)
2. Notebook-based workflow (add Quarto)
3. Data structure (integrate Framework)
4. Modularity (create more utilities)
5. Testing (add automated tests)

The key is preserving the scientific methodology while potentially improving the engineering structure.
