# Container Asset Setup for DNAnexus

## Overview

This guide explains how to upload the parkukb-analysis Docker container to DNAnexus as an asset, which avoids repeated GHCR pulls during production runs.

## Why Use an Asset?

**Without asset (current approach):**
- Each DNAnexus worker pulls 3-4 GB from GHCR when it starts
- 1-2 minute container download per worker
- Many parallel workers = many GHCR pulls

**With asset:**
- Container uploaded to DNAnexus once
- Workers load from DNAnexus internal storage (seconds)
- No external network traffic
- Faster job startup

## Prerequisites

- Linux machine with Docker installed
- DNAnexus account with access to the project
- Python 3.x

## Steps

### 1. On Your Linux Box: Setup Environment

```bash
cd /path/to/parkukb_v2

# Setup Python venv and install dx-toolkit
./scripts/setup_linux_env.sh

# Activate the environment
source .venv/bin/activate

# Login to DNAnexus
dx login
```

### 2. On Your Linux Box: Patch dx-docker (Python 3 Fix)

dx-docker has a Python 3 compatibility bug that causes a `TypeError: a bytes-like object is required, not 'str'` error. Apply the patch:

```bash
# Patch dx-docker to fix Python 3 bytes/string issue
./scripts/patch_dx_docker.sh
```

This patches the subprocess calls to decode bytes to strings. A backup is saved as `dx-docker.backup`.

### 3. On Your Linux Box: Upload Container

```bash
# This will take 10-20 minutes
./scripts/upload_container_asset.sh 2.4
```

The output will include the asset record ID:
```
Created asset record: record-J41Bxxxxxxxxxxxxxxxxxx
```

Copy this record ID!

### 4. On Your Mac/Local Machine: Update Jobs

```bash
# Update all three jobs to use the asset
./scripts/update_jobs_with_asset.sh record-J41Bxxxxxxxxxxxxxxxxxx

# Review changes
git diff jobs/*/dxapp.json
```

### 5. Redeploy Jobs

```bash
source .venv/bin/activate
cd jobs/08_rebuild_ldpred2_job && dx build -f .
cd ../09_rebuild_lassosum_job && dx build -f .
cd ../10_rebuild_prscs_job && dx build -f .
```

### 6. Test

```bash
./scripts/job-08/run_single_job.sh --test --gene APOE --cell Ast --chromosome 19 --yes
./scripts/job-09/run_single_job.sh --test --gene APOE --cell Ast --chromosome 19 --yes
./scripts/job-10/run_single_job.sh --test --gene APOE --cell Ast --chromosome 19 --yes
```

## Known Issues

### dx-docker Python 3 Compatibility Bug

**Symptom:** `TypeError: a bytes-like object is required, not 'str'` when running `dx-docker create-asset`

**Cause:** dx-docker's `shell_suppress()` function returns bytes in Python 3, but the code expects strings.

**Fix:** Run `./scripts/patch_dx_docker.sh` before uploading. The patch adds `.decode("utf-8")` to all `subprocess.check_output()` calls.

**Details:** The bug occurs in line 311 of dx-docker where it calls:
```python
image_id_list = shell_suppress(["docker", "images", "-q", "--no-trunc"]).split("\n")
```

In Python 3, `subprocess.check_output()` returns bytes, so `.split()` fails. Our patch converts bytes to strings.

## Troubleshooting

### Docker permission denied on Linux

```bash
sudo usermod -aG docker $USER
newgrp docker
```

### dx-docker not found

The setup script installs dxpy which includes dx-docker. Make sure you activated the venv:
```bash
source .venv/bin/activate
```

### Asset upload fails

Check you're logged in to DNAnexus:
```bash
dx whoami
```

## Scripts Reference

- **setup_linux_env.sh** - Create Python venv and install dx-toolkit (includes docker2aci installation)
- **patch_dx_docker.sh** - Fix Python 3 compatibility bug in dx-docker (required before upload)
- **upload_container_asset.sh** - Upload container to DNAnexus as an asset
- **update_jobs_with_asset.sh** - Update dxapp.json files with asset ID

## Timeline

Expected duration for container asset setup:
- Environment setup: 2-3 minutes
- Patching dx-docker: < 1 second
- Container upload: 10-20 minutes (depends on network speed and container size)
- Updating jobs: < 1 second
- Redeploying jobs: 1-2 minutes
- Running smoke tests: 3-5 minutes per job

Total: ~25-35 minutes for full setup and testing
