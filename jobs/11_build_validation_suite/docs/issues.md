# Known Issues to Address

- Prior validation script parsed `dx describe` output with `grep`, breaking on filename or format changes.
- `complete_overlaps.csv` was produced but never exposed as an official output artifact.
- Missing combinations or mismatched file counts went undetected until manual review.

