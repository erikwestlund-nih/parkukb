# Known Issues to Address

- Legacy job loaded only the first PLINK shard, dropping variants on additional chromosomes.
- `n_eff` was hard-coded to 424 for every gene/cell combination, ignoring real eQTL sample sizes.
- Mapped published `s` parameter directly to `delta`, leading to incorrect penalisation in `snp_lassosum2`.
- Phenotype inputs were downloaded but never used for tuning or validation.

