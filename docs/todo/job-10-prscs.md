# Job 10 – PRS-CS Tracking

## Context
- Upstream Jobs 04–06 supply formatted PLINK shards and harmonised weight files; Jobs 07–09 are being rebuilt on the shared container.
- PRS-CS must run the official Bayesian continuous shrinkage algorithm with documented phi selection and convergence diagnostics.

## Known Issues (source: `jobs/10_rebuild_prscs_job/docs/issues.md`)
- Prior workflow re-used LDpred2 outputs instead of executing PRS-CS, leading to misleading phi estimates.
- Allele matching and missing-data handling inherited issues from LDpred2, risking sign errors.
- Convergence diagnostics were absent, so surrogate outputs went unchecked.

## Acceptance Criteria (source: `jobs/10_rebuild_prscs_job/docs/acceptance-criteria.md`)
- Executes PRS-CS (or justified equivalent) with logged phi choices and convergence metrics.
- Shares harmonisation/imputation utilities with the other methods, ensuring consistent allele handling and LD reference usage.
- Demonstrates reproducible runs with documented resource requirements for scaling.

## Workplan
- [ ] Establish container-based DNAnexus applet (README, `dxapp.json`, run script) and submission scripts patterned after Jobs 07–09.
- [ ] Reuse the shared pre-flight matching/imputation helpers to prepare LD reference blocks and harmonised weights.
- [ ] Integrate official PRS-CS (Python) execution inside the analysis container, parameterised for auto and grid modes.
- [ ] Emit diagnostics covering phi trajectories, posterior summaries, and allele match statistics alongside score outputs.
- [ ] Smoke test on chr19 validation set, then map out production submission strategy.
