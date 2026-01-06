# Job 07 – PRSice2 Tracking

## Context
- Jobs 04–06 now extract and harmonise genotypes, so PRSice2 rebuild can consume their outputs.
- We need Job 07 production-ready before extending the workflow to LDpred2, lassosum, and PRS-CS.

## Known Issues (source: `jobs/07_rebuild_prsice2_job/docs/issues.md`)
- Hardcoded DNAnexus file IDs broke when datasets were refreshed or migrated.
- `sort -nu` removed chromosomes labelled `chrX`/`chrY`, leading to incomplete scoring.
- Lack of allele validation combined with fabricated alleles yielded zero matched SNPs for many targets.
- Script downloaded every chromosome shard regardless of need, wasting compute.

## Acceptance Criteria (source: `jobs/07_rebuild_prsice2_job/docs/acceptance-criteria.md`)
- PRSice2 job references manifests/configuration instead of hardcoded file IDs and succeeds on staged test inputs.
- Allele harmonisation diagnostics (matched counts, ambiguous SNP handling) emitted with each run.
- Threshold results summarised and stored for QA, with documentation covering genome-wide scaling and monitoring.

## Workplan
- [ ] Verify job pulls input manifests/configuration dynamically and remove remaining hardcoded file IDs.
- [ ] Patch chromosome handling so `chrX`/`chrY` survive sorting and scoring.
- [ ] Add or confirm allele validation plus diagnostics to prevent zero-match scenarios.
- [ ] Ensure the job only downloads required chromosome shards, with caching or filtering in place.
- [ ] Produce run documentation showing harmonisation diagnostics and threshold summaries.
- [ ] Run end-to-end on a single genotype sample, validate outputs against acceptance criteria.
- [ ] After acceptance review, scale execution across all required genotypes.

