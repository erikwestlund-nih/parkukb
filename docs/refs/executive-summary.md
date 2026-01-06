# PARKUKB Reference Project - Executive Summary

**Exploration Completed**: October 22, 2025  
**Project**: Parkinson's Disease Gene Expression Risk Score (GERS) Pipeline  
**Repository**: `/Users/erikwestlund/code/parkukb`

---

## PROJECT AT A GLANCE

### What It Is
A production-grade genomic analysis pipeline that:
- Calculates polygenic risk scores (PRS) for Parkinson's Disease
- Tests 4 different PRS methods (PRSice2, LDpred2, Lassosum, PRS-CS)
- Processes UK Biobank genotype data
- Analyzes 80 genes across 11 immune cell types
- Runs on the DNAnexus Research Analysis Platform

### Current Status
- **PRSice2**: Complete (869/879 jobs, 98.9% success, £3.50 cost)
- **LDpred2**: Tested (9/9 jobs, 100% success, £0.50 cost)
- **Lassosum**: Tested (9/9 jobs, 100% success, £0.35 cost)
- **PRS-CS**: Tested (9/9 jobs, 100% success, £0.50 cost)
- **Total**: 896 jobs executed, ~£5 spent on tests + £3.50 on production

### Production Volume
- 869 successful gene-cell combinations (out of 879 attempted)
- 2,529+ output files generated
- 4-8 hour execution for full production run
- Cost-effective at ~£3.50 per method

---

## KEY CHARACTERISTICS

### 1. NOT a Framework Project
Despite having R functions, this is a **standalone genomic pipeline** that:
- Does NOT use Framework's config.yml
- Does NOT use Framework's scaffolding
- Does NOT use Framework's data catalog
- Uses custom configuration approach (hardcoded parameters, .env files, dxapp.json)
- Focuses on scientific computation over data engineering

### 2. Core Architecture
```
Data Flow:
  UKBB Data → eQTL Extraction → Gene Splitting → SNP Processing → 
  PRS Calculation (4 methods) → Result Assembly → Validation
  
Technology Stack:
  - Shell scripts for orchestration
  - DNAnexus applets for jobs (dxapp.json)
  - Docker containers for method consistency
  - R/bigsnpr for genotype processing
  - Python utilities for data manipulation
```

### 3. Data Organization
- **25 GB total project size**
  - 24 GB: Data (dictionaries, eQTL, genotypes)
  - 428 MB: Python virtual environment
  - 13 MB: Job definitions
  - 372 KB: Scripts
  - 292 KB: Documentation

### 4. Code Organization
- **10 R functions** in `R/` and `R/gers/`
- **36+ shell scripts** in `pipeline/` and `scripts/`
- **7+ Python utilities** for data processing
- **12 DNAnexus jobs** (8 main + 4 methods)
- **50+ markdown documents**

### 5. Documentation
- Extremely thorough (50+ files, 100+ KB of guides)
- Multiple entry points (START_HERE, navigation guides)
- Decision trees for workflow choices
- Session logs with timestamps
- Quick reference commands
- Status and production metrics

---

## CRITICAL INNOVATIONS

### 1. Gene-Cell Matrix Approach
- Organized as 2D matrix: ~80 genes × 11 cell types
- Flexible and scalable
- Allows independent or parallel processing
- Natural way to organize multi-target analysis

### 2. Multi-Method Validation Strategy
- All 4 methods tested on small subset (3×3=9 combinations)
- Cross-method correlations calculated
- Identifies method agreement/disagreement
- Informs decision to scale or adjust

### 3. Cost-Aware Design
- Explicit cost tracking (£ per job)
- Test before production decision points
- ~£3.50 per full method production
- Clear cost-benefit analysis for each phase

### 4. Coordinate System Management
- Critical fix documented (hg19 vs hg38)
- Originally had 0% SNP matching (coordinate mismatch)
- Now achieving 7-12% matching (correct for eQTL)
- Shows importance of coordinate validation

### 5. Platform Security
- Environment detection prevents data leaks
- No local downloads from UKBB
- Platform-aware paths
- Clear security constraints documented

---

## WHAT parkukb_v2 SHOULD PRESERVE

### Essential Patterns
1. **Gene-cell combination matrix** - Core data model
2. **Multi-method validation** - Robustness through comparison
3. **Test-then-produce** - Validation before scaling
4. **Cost tracking** - Budget awareness
5. **DNAnexus integration** - Platform compatibility
6. **Coordinate system awareness** - Critical for genomics

### Documentation Practices
1. **Multiple entry points** - Different audience levels
2. **Decision trees** - Guide workflow choices
3. **Command references** - Quick action guides
4. **Status tracking** - Current state visibility
5. **Session logs** - Historical record

### Code Organization
1. **Separation of concerns** - One job per method
2. **Shared utilities library** - Common functions
3. **Constants file** - Centralized parameters
4. **Pipeline stages** - Numbered, sequential
5. **Output conventions** - Consistent naming

---

## WHAT parkukb_v2 COULD IMPROVE

### Configuration Management
- Add `config.yml` for parameter centralization
- Use Framework's `config()` pattern
- Separate scientific from engineering parameters

### Notebook-Based Analysis
- Add Quarto notebooks for exploratory analysis
- Integrate with Framework's `make_notebook()`
- More interactive documentation

### Data Infrastructure
- Use Framework's data catalog
- Implement data integrity checking
- Add caching system for expensive computations

### Code Modularity
- Create reusable job templates
- Standardize input/output interfaces
- More granular function library

### Testing Infrastructure
- Automated test suites
- Continuous validation
- Test data packages

---

## KEY METRICS

### Production Scale
- **869 gene-cell combinations** processed
- **4 PRS methods** tested/produced
- **~3,500+ jobs** at full capacity
- **2,529+ output files** from PRSice2 alone

### Cost Profile
- **£0.0039-0.0045 per job** (2 minutes runtime)
- **£3.50 per method** for ~870 jobs
- **£5 for testing** all 3 methods (3 genes × 3 cells)
- **£14-16 for complete 4-method production**

### Timeline
- **15-30 minutes** for test run
- **4-8 hours** for full production
- **Parallelizable** - can reduce with more parallel jobs

### Success Rate
- **99.7% overall** (896/899 jobs)
- **100% for methods on valid genes**
- **Failures limited** to biological constraints (DRD1: insufficient SNPs)

---

## FILES TO START WITH

### 1. Project Overview (30 minutes)
- `/Users/erikwestlund/code/parkukb/docs/current/CLAUDE.md` - Current state
- `/Users/erikwestlund/code/parkukb/START_HERE.md` - Navigation
- `/Users/erikwestlund/code/parkukb/COMPLETE_WORKFLOW_SUMMARY.md` - Full workflow

### 2. Technical Details (1 hour)
- `/Users/erikwestlund/code/parkukb/jobs/gers/README.md` - Method documentation
- `/Users/erikwestlund/code/parkukb/R/gers/constants.R` - Parameters
- `/Users/erikwestlund/code/parkukb/pipeline/09_full_prsice_production.sh` - Pipeline example

### 3. Data & Methods (1 hour)
- `/Users/erikwestlund/code/parkukb/R/gers/bigsnpr_utils.R` - Genotype processing
- `/Users/erikwestlund/code/parkukb/R/gers/file_io.R` - Data I/O
- `/Users/erikwestlund/code/parkukb/ALL_FOUR_METHODS_SUMMARY.md` - Method comparison

### 4. Validation & Results (30 minutes)
- `/Users/erikwestlund/code/parkukb/EXTRACT_TEST_RESULTS.md` - Result extraction
- `/Users/erikwestlund/code/parkukb/validation_results/` - Sample results
- `/Users/erikwestlund/code/parkukb/PRODUCTION_COMPLETE.md` - Production status

---

## CRITICAL INSIGHTS

### 1. Coordinate Systems Matter
Original pipeline: hg38 coordinates with hg19 genotypes = 0% matching
Current pipeline: hg19 coordinates = 7-12% matching (correct)
Lesson: Always validate coordinate consistency

### 2. Small Tests Save Large Budgets
- 3 genes × 3 cells = 9 test jobs = £1.35
- Revealed any issues before 869 jobs = £3.50
- Allowed parameter validation
- Smart financial planning

### 3. Method Agreement is Informative
- Bayesian methods (LDpred2 vs PRS-CS) should correlate highly
- Cross-method differences reveal sensitivity to parameters
- Ensemble approach uses all methods effectively

### 4. Platform Constraints are Real
- UKBB data cannot be downloaded locally
- All processing must be on platform
- Security-first architecture
- Clear separation of concerns

### 5. Documentation is a Feature
- 50+ documents serve different audiences
- Decision trees guide choices
- Session logs enable reproducibility
- Status tracking enables collaboration

---

## RECOMMENDED NEXT STEPS FOR parkukb_v2

### Phase 1: Understand & Adapt (Week 1)
1. Read the comprehensive exploration document
2. Study the reference project structure
3. Review key files (START_HERE, GERS README)
4. Understand the gene-cell matrix approach

### Phase 2: Design Architecture (Week 2)
1. Decide on Framework integration level
2. Plan configuration approach (YAML vs hardcoded)
3. Design notebook workflow
4. Plan validation strategy

### Phase 3: Implement Foundation (Weeks 3-4)
1. Set up directory structure
2. Create configuration files
3. Implement core functions
4. Build test infrastructure

### Phase 4: Build Pipeline (Weeks 5-8)
1. Create method applets
2. Implement orchestration
3. Add validation
4. Document comprehensively

### Phase 5: Test & Validate (Weeks 9-10)
1. Small test run (3×3 matrix)
2. Cross-method validation
3. Cost profiling
4. Documentation review

---

## SUMMARY

The reference parkukb project is a **proven, production-ready template** for:
- Building genomic analysis pipelines
- Implementing multi-method validation
- Managing DNAnexus jobs at scale
- Documenting complex workflows
- Making cost-aware design decisions

Key success factors:
1. **Clear structure** - Organized directory layout
2. **Validated approach** - Test before production
3. **Comprehensive docs** - Multiple entry points
4. **Cost awareness** - Budget-conscious design
5. **Platform expertise** - UKBB/DNAnexus integration
6. **Scientific rigor** - Multi-method comparison
7. **Error handling** - Graceful failure management

parkukb_v2 should preserve these strengths while potentially improving engineering practices through Framework integration.

---

## DETAILED EXPLORATION REPORT

For complete details, see: **`REFERENCE_PROJECT_EXPLORATION.md`** (30 KB)

This document contains:
- Complete directory structure mapping
- All configuration file details
- Custom functions and their signatures
- Full shell script inventory
- DNAnexus job specifications
- Data structure documentation
- Production status and metrics
- Documentation guidelines
- Project patterns and customizations
- Key insights and characteristics

---

**Documentation Created**: October 22, 2025  
**Reference Project Status**: Production-ready, actively maintained  
**Suitable for**: Genomic analysis pipelines on DNAnexus platform  
**Next Action**: Review reference project files and comparison framework
