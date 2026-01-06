# Known Issues to Address

- Mixed chromosome labels (`chr19` vs `19`) previously caused SNP extraction mismatches.
- Window bounds were not clamped, enabling negative coordinates or positions beyond chromosome ends.
- Multiple effect-size columns existed in source eQTL tables, leading downstream jobs to select incorrect fields.
- Manifest CSVs lacked provenance and versioning.

