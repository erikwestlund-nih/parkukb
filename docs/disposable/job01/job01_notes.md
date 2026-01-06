# Job 01 · Container Build & Validation (DISPOSABLE DRAFT)

> **Scope:** Interim notes for review. Content will migrate into the permanent Quarto notebook once approved.

## 1. Inputs

- **Local build context**: `jobs/01_create_analysis_container/` (Dockerfile, requirements, build scripts).
- **Config references**: `config.yml -> containers.analysis` (registry, image name, version 2.3).
- **Helper scripts**:
  - `scripts/build-container.sh` — orchestrates local build/push to GHCR.
  - `jobs/01_create_analysis_container/build.sh` — job-scoped builder invoked by helper script.
  - `jobs/01_create_analysis_container/test-applet/src/smoke_test.sh` — DNAnexus smoke test payload.
- **DNAnexus artefacts**:
  - Test applet folder: `jobs/01_create_analysis_container/test-applet/` (contains `dxapp.json`, shell driver).
  - Production asset metadata: `jobs/01_create_analysis_container/build-applet/` (structure mirrors test applet).

## 2. Methods / Approach

- **Execution flow**: Local Docker build + GHCR push, validated via DNAnexus applet `parkukb_container_smoke_test`.
- **Tooling**:
  - Docker 20.10+ (`docker`, `docker compose`) for build/test/push cycle.
  - `dx-toolkit` CLI for packaging/running the smoke-test applet.
  - GHCR authentication for image distribution (`ghcr.io/jhbiostatcenter`).
- **Runtime characteristics**:
  - Smoke test runs on DNAnexus `mem1_ssd2_v2_x8` (per `test-applet/dxapp.json`).
  - Container bundles R 4.4.1, Python 3.x venv (dxpy, pandas, numpy, duckdb), PLINK2, liftOver, bigsnpr ≥1.12.18.

## 3. Outputs

- **Local artefacts**:
  - Tagged container image (e.g., `ghcr.io/jhbiostatcenter/parkukb-analysis:2.3`).
  - Smoke-test logs stored under `jobs/01_create_analysis_container/test-applet/` when downloaded via `dx`.
- **Platform artefacts**:
  - `smoke_test_*.log` — verifies package imports, tool availability, parallel execution.
  - `package_manifest.csv` — SBOM snapshot of container packages.
  - `system_info.txt` — instance metadata (CPU, memory, OS release).
- **Downstream consumers**:
  - Jobs 02–10 rely on this container via asset dependency: see `dxapp.json` (`assetDepends` entry `ghcr.io/jhbiostatcenter/parkukb-analysis:2.X` placeholder).

## 4. Dependency Notes

- **Build-time**: Docker, GNU Make (used by scripts), bash, git.
- **Runtime**: No external data files; container must be retrievable from GHCR within DNAnexus platform network policies.
- **Credential flow**:
  - GHCR push requires PAT or GHCR token.
  - DNAnexus asset creation uses `dx-docker` workflow (`scripts/update_jobs_with_asset.sh`, `upload_container_asset.sh`).

## 5. Execution Walkthrough (Current State)

1. `./scripts/build-container.sh --version 2.3 --push`
   - Calls `build.sh`, runs compose smoke tests, pushes tagged GHCR image.
2. `./scripts/01_run_container_smoke_test.sh`
   - Builds DNAnexus test applet (unless `--skip-build`) and launches `dx run` with the specified `--container-image`.
   - Accepts `--async`, `--dry-run`, and `--yes` flags to match other job launchers.
3. `dx download <job-id>:smoke_test_*.log` etc.
   - Summaries pulled locally for QA; only these logs should be referenced in documentation (no raw data).

## 6. Validation Highlights (from README + software.md)

- Confirms:
  - R package load (bigsnpr ≥1.12.18, tidyverse, survival).
  - Python venv operations (dxpy, pandas, numpy, duckdb).
  - Genomic tools (PLINK2, liftOver).
  - Parallel configuration by launching multi-threaded jobs.
  - SBOM export to track dependency versions.
- Known issues: ensure asset ID in downstream jobs updated when container version changes (check `config.yml` + `dxapp.json`).

## 7. Outstanding Questions / To-Do Before Notebook Migration

- Verify latest image tag used across jobs (README mentions 2.0; config.yml says 2.3; dxapp.json references 2.4 asset placeholder).
- Confirm location of most recent smoke-test logs for inclusion in notebook summaries.
- Decide whether to automate SBOM download in documentation helper script or leave as manual step.
