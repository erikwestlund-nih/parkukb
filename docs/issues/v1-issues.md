# v1 Pipeline Issues

Initial audit of the `parkukb` production pipeline revealed multiple reliability and methodological issues that should be addressed before re-running or porting the workflow. The notes below capture the key problems by scope.

## Cross-Job Problems
- **Allele fabrications** – `format_snps_for_prs.R` fills missing `A1/A2` with literal `"A"`/`"G"`, so PRSice rejects every variant while LDpred2/Lassosum/PRS-CS ingest mismatched strands (`jobs/format_snps_for_prs/resources/format_snps_for_prs.R:97-100`).
- **Chromosome coverage** – All three R-based scoring scripts (`ldpred2`, `lassosum`, `prscs`) only attach the first PLINK prefix they read; jobs covering >1 chromosome silently drop variants (`…ldpred2_gers_docker.R:72-79`, `…lassosum_gers_docker.R:70-74`, `…prscs_gers_docker.R:66-70`).
- **Missing-data handling** – Each script materialises `G[, snp_indices]` to count NAs, which allocates tens of gigabytes and crashes dense loci (SNCA/LRRK2/GBA for dc, cd8nc). The follow-up call to `snp_fastImputeSimple` is misused, so missing dosages remain even when memory permits (`ldpred2`: line 182+, similar in others).
- **Allele harmonisation** – None of the pipelines invoke `snp_match`/equivalent, so strand flips and palindromic SNPs propagate unchecked, making effect directions unreliable across all methods.

These systemic problems explain the production gaps:
- **17 combinations missing from PRSice2** – hard-coded alleles cause PRSice to discard the entire base file.
- **5 combinations missing from LDpred2/Lassosum/PRS-CS** – memory blow-ups during `G[, snp_indices]` on large windows.

## Job 1: SNP Extraction (`jobs/extract_target_snps`)
- The DNAnexus app claims to create per-gene BGEN slices but only filters the eQTL summary table; there is no `bgenix`/`qctool` extraction (`resources/extract_target_snps.R`).
- No `set -euo pipefail` or download checks in `src/extract_snps.sh`; partial failures still upload empty outputs.
- Window bounds can go negative, and chromosome harmonisation misses mixed `chr19` vs `19` cases.

**Fix ideas**: enforce shell safety flags, clamp windows, harmonise chromosomes robustly, and actually call `bgenix` to produce genotype subsets.

## Job 2: SNP Formatting (`jobs/format_snps_for_prs`)
- Alleles are guessed; multi-allelic variants are collapsed by position; p-values of 0 drop entire rows when computing SE via `qnorm(p/2)`.
- SNP IDs default to `chr:pos`, but UKBB BIMs use `chr:pos:ref:alt`, so even correctly harmonised alleles miss the lookup.

**Fix ideas**: require trustworthy allele columns (or pull from BIM), cap p-values before `qnorm`, preserve multi-allelic records, and output IDs matching the genotype reference. Emit harmonisation diagnostics per combination.

## Job 3: PRSice2 (`jobs/gers/prsice`)
- Hard-coded DNAnexus file IDs for PLINK data and a comma-joined `--target` flag break as soon as an extra chromosome is needed.
- No allele sanity checks; combined with the fabricated alleles, PRSice routinely has zero matched SNPs.
- Parameter choices (`clump-p 1.0`, `keep-ambig`) diverge from standard practice and amplify strand-risk.

**Fix ideas**: generate per-job PLINK subsets upstream or accept a manifest, refuse to run on mismatched alleles, surface matched SNP counts in the summary.

## Job 4: LDpred2 (`jobs/gers/ldpred2`)
- Ignores the provided LD reference and only uses the first chromosome’s genotypes.
- `snp_fastImputeSimple` result misinterpreted; missing dosages persist.
- Alleles matched solely by `CHR/BP`.

**Fix ideas**: attach every PLINK prefix, call `snp_match`, stream blockwise LD using the intended reference panel, and replace the NA-counting pattern with metadata (`big_counts_na`).

## Job 5: Lassosum (`jobs/gers/lassosum`)
- Same chromosome, allele, and imputation bugs as LDpred2.
- Effective sample size hard-coded to 424, regardless of input.
- Uses `delta = s` inside `snp_lassosum2`, which is not PI’s published `s` parameterisation; the output diverges from the intended elastic-net mix.
- Downloads phenotype data but never uses it (no tuning/validation).

**Fix ideas**: derive `n_eff` per gene, use the official lassosum pipeline or ensure `s` is translated correctly, and wire in validation if phenotypes are available.

## Job 6: PRS-CS (`jobs/gers/prscs`)
- Not actually PRS-CS; approximates the method via LDpred2-grid, so there is no MCMC shrinkage.
- All chromosome/allele/imputation issues from above apply.
- `phi` estimation recycles LDpred2 h² without considering block size or phenotype variance, yielding arbitrary priors.

**Fix ideas**: integrate the real Python PRS-CS workflow, or clearly document that the current job is a surrogate and adopt consistent hyper-parameter handling.

## Job 7: Validation Inventory (`jobs/validate_all_results`)
- Filename parsing assumes genes/cell types never contain extra underscores.
- Sequential `dx describe` calls do not scale; `complete_overlaps.csv` is uploaded but not exposed as an output.

**Fix ideas**: parse in R with a single regex (or consume a manifest), parallelise or batch `dx describe`, and publish all generated CSVs as formal outputs.

## Validation Checklist to Add
1. Rebuild weights with real allele harmonisation and rerun an APOE + SNCA pair through all four methods; record matched SNP counts and flip rates.
2. Capture per-job diagnostics (matched SNPs, h² traces, lambda/s selections) alongside scores.
3. Cross-check per-individual PRS distributions across methods once allele issues are resolved.
4. Ensure the validation job flags any combination missing from one or more methods so gaps surface immediately.

These issues should be resolved before porting the pipeline into the new repository.
