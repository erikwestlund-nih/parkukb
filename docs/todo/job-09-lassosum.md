# Job 09 – Lassosum Tracking

## Context
- Jobs 04–06 deliver cleaned PLINK shards and harmonised weight files; Jobs 07–08 are now containerised.
- Lassosum must run across multi-chromosome inputs, honour configurable λ/s grids, and expose diagnostics for QA parity with other PRS methods.

## Known Issues (source: `jobs/09_rebuild_lassosum_job/docs/issues.md`)
- Legacy implementation processed only the first PLINK shard, silently dropping additional chromosomes.
- Effective sample size (`n_eff`) was hard-coded to 424 for every run.
- Incorrectly mapped published `s` parameter to lassosum2’s `delta`, producing the wrong penalisation path.
- Downloaded phenotypes but never used them for tuning/validation.

## Acceptance Criteria (source: `jobs/09_rebuild_lassosum_job/docs/acceptance-criteria.md`)
- Executes lassosum over configurable λ/s grids with correct parameter translation and records the selected combination.
- Propagates effective sample sizes from metadata and captures match/imputation diagnostics.
- Emits per-parameter score/beta outputs ready for downstream QC and association analyses.

## Workplan
- [ ] Scaffold container-based DNAnexus applet (README, `dxapp.json`, run script) and submission tooling mirroring Jobs 07–08.
- [ ] Implement `bigsnpr::snp_match`-based pre-flight to log allele flips/drops.
- [ ] Load multi-chromosome PLINK shards, impute missing dosages, and compute lassosum2 grids using containerised R.
- [ ] Surface per-grid diagnostics (λ, s, pseudo-R², selected combination) and effective sample sizes in JSON summaries.
- [ ] Smoke test on chr19 validation set, then document scaling strategy for production manifests.
