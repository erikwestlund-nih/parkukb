# Documentation Guidelines

## File Naming Standards

**Always use kebab-case for documentation files:**
- ✅ `executive-summary.md`
- ✅ `reference-project-exploration.md`
- ✅ `v1-issues.md`
- ❌ `EXECUTIVE_SUMMARY.md`
- ❌ `Reference_Project_Exploration.md`
- ❌ `v1Issues.md`

## Documentation Organization

### Directory Structure

```
docs/
├── CLAUDE.md                    # This file - documentation guidelines
├── project-summary.md           # Project overview and objectives
├── refs/                        # Reference documentation
│   ├── executive-summary.md
│   ├── reference-project-exploration.md
│   ├── comparison-framework.md
│   └── reference-documentation-index.md
├── issues/                      # Issue tracking
│   └── v1-issues.md
└── todo/                        # Task tracking (12 job files)
    ├── 1-create-analysis-container.md
    ├── 2-extract-phenotype-data.md
    └── ...
```

### Where to Save Documentation

**Reference Materials** → `docs/refs/`
- Exploration reports
- Comparison frameworks
- External documentation summaries
- Background research

**Issues & Bugs** → `docs/issues/`
- Known issues
- Bug reports
- Blockers and constraints
- Lessons learned from v1

**Task Tracking** → `docs/todo/`
- Job implementation tasks
- Feature development tracking
- Acceptance criteria
- Progress updates

**Project Documentation** → `docs/` (root level)
- Project summary
- High-level overviews
- Getting started guides
- This guidelines file

## Writing Style

**Keep documentation terse and to the point:**
- Use bullet points and short paragraphs
- Lead with the most important information
- Use headers to organize content
- Include examples where helpful
- Link to detailed references rather than duplicating content

**Example - Terse and Clear:**
```markdown
## SNP Harmonization

**Problem:** v1 fabricated missing alleles as "A"/"G"

**Solution:**
- Extract actual alleles from genotype data
- Implement strand flipping
- Handle palindromic SNPs properly

**Reference:** See `docs/issues/v1-issues.md` for details
```

**Not This - Too Verbose:**
```markdown
## SNP Harmonization

In the previous version of the pipeline, we discovered that when
allele information was missing from the summary statistics, the
code would automatically fill in the A1 and A2 fields with "A"
and "G" respectively. This was problematic because...
[continues for several paragraphs]
```

## File Purpose Guidelines

**When creating new documentation:**

1. **Choose the right location** based on content type
2. **Use kebab-case** for the filename
3. **Start with a clear header** stating the purpose
4. **Keep it focused** - one topic per file
5. **Link to related docs** rather than duplicating

## Examples

### Good Documentation Practices

**File:** `docs/refs/prs-method-comparison.md`
```markdown
# PRS Method Comparison

## Methods
- PRSice2: P-value thresholding
- LDpred2: Bayesian with LD
- Lassosum: Penalized regression
- PRS-CS: MCMC Bayesian

## Expected Correlations
- Bayesian methods (LDpred2 vs PRS-CS): r > 0.8
- All methods on same gene: r > 0.6

## References
- Methods documentation: `jobs/gers/README.md`
- v1 results: `/Users/erikwestlund/code/parkukb/ALL_FOUR_METHODS_SUMMARY.md`
```

**File:** `docs/issues/coordinate-system-mismatch.md`
```markdown
# Coordinate System Mismatch Issue

## Problem
v1 used hg38 eQTL coordinates with hg19 genotypes → 0% SNP matching

## Impact
- No valid PRS scores
- Silent failure (no error thrown)
- Wasted compute resources

## Solution
- Verify genome build for all input data
- Document build in data catalog
- Add coordinate system checks in validation

## Status
Fixed in v2 - all data uses hg19
```

### Bad Documentation Practices

❌ Creating files in project root when they belong in `docs/`
❌ Using SCREAMING_CASE.md or camelCase.md filenames
❌ Writing long narrative documentation when bullet points suffice
❌ Duplicating information across multiple files
❌ Creating documentation without clear organization

## Maintenance

**When updating documentation:**
- Keep existing structure unless reorganizing
- Update index/navigation files when adding new docs
- Remove outdated documentation rather than leaving stale files
- Use git history for "version 1" documentation rather than keeping old files

## Questions?

See root `CLAUDE.md` for overall project instructions and Framework guidelines.
