# Known Issues to Address

- Hardcoded DNAnexus file IDs broke when datasets were refreshed or migrated.
- `sort -nu` removed chromosomes labelled `chrX`/`chrY`, leading to incomplete scoring.
- Lack of allele validation combined with fabricated alleles yielded zero matched SNPs for many targets.
- Script downloaded every chromosome shard regardless of need, wasting compute.

