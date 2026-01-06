# TODO – Rebuild LDpred2 Job

- [ ] Implement the LDpred2 workflow described in `docs/todo/job-08-ldpred2.md`, loading all required PLINK shards and sparse LD matrices.
- [ ] Use `snp_match` (or equivalent) for allele harmonisation and persist flip/drop diagnostics.
- [ ] Honour configurable LD reference inputs and shrinkage parameters from Framework config.
- [ ] Record convergence diagnostics (h², polygenicity, chain summaries) with each run.
