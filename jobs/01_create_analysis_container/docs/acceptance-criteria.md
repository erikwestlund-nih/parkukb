# Acceptance Criteria

## Container Publishing
- Versioned image published to GHCR (no `:latest` tag)
- OCI image metadata includes provenance and checksums
- **Status**: Complete - `ghcr.io/jhbiostatcenter/parkukb-analysis:2.0` published with full OCI metadata

## Build Reproducibility
- Build script regenerates image consistently
- Package versions pinned and manifests captured
- **Status**: Complete - `scripts/build-container.sh` builds from Dockerfile with explicit version pins

## Platform Testing
- Test applet pulls container from GHCR on DNAnexus
- Container loads required genomic tooling (R, bigsnpr, data.table)
- Smoke tests pass on UKBB platform
- **Status**: Complete - job-J3xjqpQJzG9PJyxPG2kzGXV2 passed all tests (runtime 3:53)

