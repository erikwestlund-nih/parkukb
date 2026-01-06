# Parkinson's UKBB GERS Analysis v2 - Claude Code Instructions

## CRITICAL: Writing Style

- Never use emojis, emoticons, or any non-ASCII symbols.
- Keep all documentation, commits, and code in plain text.
- Use native pipe `|>` in all R code (no `%>%`).
- Leave a blank line before every markdown list that follows a colon.

## Project Snapshot

- Modernize the Parkinson's Disease GERS pipeline while preserving the gene × cell matrix (~80 genes across immune and brain cell types).
- Run four PRS methods (PRSice2, LDpred2, Lassosum, PRS-CS) and cross-validate results.
- Address legacy v1 bugs (see `docs/issues/v1-issues.md`) and document fixes.
- Reference material lives in `/Users/erikwestlund/code/parkukb/` plus `docs/refs/*`.

## Technical Guardrails

- Genome builds: UKBB genotypes are hg19; confirm eQTL sources and document conversions.
- Allele handling: perform proper harmonization/strand checks; never fabricate alleles.
- SNP identifiers: be explicit about format (rsID vs chr:pos:ref:alt) at each step.
- Sample sizes: derive per gene-cell combination from underlying data, not constants.

## Workflow Notes

- Call `scaffold()` at the start of every R session; keep reusable code in `functions/`.
- Jobs stay organized as `jobs/NN_*` with science/software/acceptance/todo/issues docs.
- Use 3 gene × 3 cell smoke tests before large runs; record expected cost and runtime.
- Capture QC plots and summaries in notebooks under `notebooks/` (one question per notebook).

## Platform Boundaries

- UK Biobank data never leaves DNAnexus; local work is limited to code, docs, and synthetic/public samples.
- Document DNAnexus job expectations (resources, cost, validation) alongside each job.
- Keep cost tracking and validation outputs up to date so production runs remain predictable.

## Local File Paths

**CRITICAL:** When saving files locally, use descriptive names under `outputs/summaries/`:

**Correct:**
```r
file.path("outputs", "summaries", "phenotype_extraction", "phenotype_summary.txt")
file.path("outputs", "summaries", "genotype_extraction", "extraction_summary.txt")
file.path("outputs", "summaries", "ldpred2_scores", "ldpred2_summary.txt")
file.path("outputs", "figures", "prs_comparison.png")
```

**Summary directory names (use descriptive names, not job numbers):**
- `outputs/summaries/phenotype_extraction/` - Job 02
- `outputs/summaries/genotype_extraction/` - Job 04
- `outputs/summaries/genotype_formatting/` - Job 05
- `outputs/summaries/weight_harmonization/` - Job 06
- `outputs/summaries/prsice2_scores/` - Job 07
- `outputs/summaries/ldpred2_scores/` - Job 08
- `outputs/summaries/lassosum_scores/` - Job 09
- `outputs/summaries/prscs_scores/` - Job 10 (when complete)

**Other output directories:**
- `outputs/figures/` - Plots and visualizations
- `outputs/tables/` - Processed tables
- `/outputs/` on DNAnexus - Platform data storage (different context)

## Validation Checklist

- Build QC metrics for each processing step (SNP counts, allele frequency sanity checks, cross-method comparisons).
- Record assumptions, parameters, and unresolved issues in the corresponding job docs.
- Flag coordinate or allele anomalies immediately and trace them back to source data.

### /brief - Write Session Brief

If the session is wrapping up and the user types `/brief` or asks to "write the brief", do the following:

1. Review `/Users/erikwestlund/code/parkukb_v2/Brief.md` for content worth retaining.
2. Overwrite the file with a thorough brief that covers progress, key decisions, pending work, important technical details, and any context the compact view might lose.
3. Start the brief with the current date and time in EST.

Purpose: preserve critical session context outside the compact mode. Use it after major progress, significant architectural choices, before compacting important work, or whenever the user asks for it.
