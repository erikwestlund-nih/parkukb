# Known Issues to Address

- Legacy job loaded only the first `.rds` file, silently dropping SNPs on other chromosomes.
- Allele matching relied on `CHR/BP` equality, ignoring strand flips and ambiguous SNPs.
- Missing-data imputation misused `snp_fastImputeSimple`, leaving NA dosages untouched.
- `ld_reference` argument was unused, preventing reproducible LD modelling.

