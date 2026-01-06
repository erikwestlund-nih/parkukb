# Job 08 – LDpred2 Tracking

## Context
- Jobs 04–06 deliver formatted PLINK shards and harmonised weight files; Job 07 (PRSice2) is now scaffolded.
- LDpred2 must ingest multiple chromosomes per gene/cell combo, leverage configurable LD references, and surface convergence diagnostics.

## Known Issues (source: `jobs/08_rebuild_ldpred2_job/docs/issues.md`)
- Legacy workflow only loaded the first `.rds` weight shard, silently dropping remaining chromosomes.
- Allele matching ignored strand flips/ambiguous SNPs, relying solely on `CHR/BP`.
- Missing data imputation misused `snp_fastImputeSimple`, leaving NA dosages untouched.
- `ld_reference` argument unused, preventing reproducible LD modelling.

## Acceptance Criteria (source: `jobs/08_rebuild_ldpred2_job/docs/acceptance-criteria.md`)
- Handles multi-chromosome inputs with full allele harmonisation and documented diagnostics.
- Consumes LD reference and shrinkage parameters from manifests/config at runtime with provenance logging.
- Emits convergence metrics (posterior h², proportion of causal SNPs, chain summaries) alongside scores for QA.

## Workplan
- [ ] Implement DNAnexus applet scaffolding (README, `dxapp.json`, run script) and submission tooling mirroring Job 07 patterns.
- [ ] Add pre-flight checks using `bigsnpr::snp_match` with detailed flip/drop diagnostics.
- [ ] Support multi-chromosome LD blocks via configurable LD reference inputs and sparse LD matrices.
- [ ] Correct NA imputation using `snp_fastImputeSimple` (or better) with verification.
- [ ] Capture LDpred2 convergence metrics (posterior h², p, ESS, iterations) and save alongside score outputs.
- [ ] Smoke test on chr19 validation set before scaling to full production manifest.
