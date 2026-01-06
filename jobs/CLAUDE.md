
# Claude Instructions for UKBB Jobs

## Directory & Numbering Rules
- Store every DNAnexus applet/job under `jobs/NN_name/` where `NN` is a two-digit execution order (e.g., `jobs/01_extract_snps/`).
- Each job folder must contain:
  - `README.md` documenting purpose, usage, and quick reference (root level)
  - `dxapp.json` (or equivalent spec) describing inputs, outputs, and instance types
  - `docs/` subdirectory with:
    - `science.md` - Scientific rationale and references
    - `software.md` - Software documentation and links
    - `acceptance-criteria.md` - Success criteria for this job
    - `todo.md` - Implementation tasks
    - `issues.md` - Known issues and blockers
    - Additional workflow docs as needed
  - `resources/` or `src/` with the code used by the applet
  - Optional `scripts/` for helper submission or monitoring tools (parameterized via config)
- Keep numbering contiguous; if inserting a new step, renumber the remaining directories in the same PR.

## Platform Expectations
- Jobs run on the secure UK Biobank DNAnexus environment. Never download cohort data to local machines.
- Always confirm environment (`dx` CLI availability, presence of `/home/dnanexus`) before submitting or inspecting jobs.
- Reference files by project-relative paths or file IDs; do not hardcode analyst-specific directories.

## Parameterization & Reproducibility
- All applets must expose parameters for gene lists, cell manifests, coordinate windows, reference builds, and platform paths. Default values come from `config.yml`/`settings/` or helper functions in `functions/`.
- Submission scripts should load Framework (`scaffold()`) and pull configuration via `config()` rather than embedding literals.
- Persist job metadata (inputs, outputs, instance type, run notes) using `result_save()` or dedicated logging helpers so reruns can be audited.
- When preparing test fixtures, store them in the data catalog (public/private) and load with `load_data()` to avoid ad-hoc scratch paths.

## Workflow Principles
- Structure jobs to be modular: extraction → formatting → scoring → validation. Each step should accept outputs from the previous step without manual file moves.
- Embed validation checkpoints (coordinate system checks, column presence, SNP counts) in the job code; fail fast with informative errors.
- Use Framework caching (`get_or_cache()`) for expensive intermediate computations that stay on the UKBB platform.
- Provide monitoring scripts that accept job IDs or logical names as parameters so they can be reused across runs.

## Documentation Expectations
- Update this directory's README/CLAUDE files whenever workflow steps change (new parameters, resource requirements, instance sizing).
- Cross-reference `docs/project-summary.md` for high-level goals and ensure job docs reflect the agreed reproducibility standards.
- When integrating new jobs, add summary notes to `docs/issues/` or relevant notebooks describing validation status.

## Error Handling & Debugging Principles

### Strict Error Handling (Bash Scripts)

**ALWAYS start bash scripts with:**
```bash
#!/bin/bash
set -Eeuo pipefail
IFS=$'\n\t'

log() { printf '[%s] %s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "$*"; }
trap 'st=$?; log "FATAL: $BASH_COMMAND exited with $st at line $LINENO"; exit $st' ERR
```

**Why:**
- `set -Eeuo pipefail`: Fail on any error, undefined variables, or pipeline failures
- `trap ERR`: Catches failures and logs exact line number and command
- No silent failures - every error is loud and explicit

**Handle expected failures:**
```bash
# BAD: command fails in strict mode
RESULT=$(command_that_might_fail)

# GOOD: handle expected failure
set +e
RESULT=$(command_that_might_fail)
EXIT_CODE=$?
set -e

if [ $EXIT_CODE -ne 0 ]; then
    log "Expected failure handled: ..."
fi
```

### Docker Resource Configuration

**ALWAYS configure CPUs and thread environment variables:**
```bash
docker run --rm \
    --cpus="${num_threads:-8}" \
    -e OMP_NUM_THREADS="${num_threads:-8}" \
    -e MKL_NUM_THREADS="${num_threads:-8}" \
    -e OPENBLAS_NUM_THREADS="${num_threads:-8}" \
    -e NUMEXPR_NUM_THREADS="${num_threads:-8}" \
    -v "$WORKDIR:/work" -w /work \
    "$CONTAINER_IMAGE" \
    <command>
```

**Why:**
- Without `--cpus`, container sees 1 CPU regardless of host
- Without thread env vars, libraries default to 1 thread
- Wastes computational resources and time

### File Existence Assertions

**ALWAYS verify critical outputs exist before proceeding:**
```bash
# After a processing step
test -s "$OUTPUT_FILE" || { log "ERROR: Missing output: $OUTPUT_FILE"; exit 10; }
test -s "$SUMMARY_FILE" || { log "ERROR: Missing summary: $SUMMARY_FILE"; exit 11; }
```

**Why:**
- Prevents silent failures from propagating
- Exit codes help identify which validation failed
- Forces explicit error messages

### Container Path vs Host Path

**CRITICAL:** Be explicit about paths that exist in container vs host:
```bash
# BAD: Checks host filesystem for container-only path
if [ -d "/opt/prscs/ref/ldblk_1kg_eur" ]; then
    USE_LD_REF=true  # Always false on host!
fi

# GOOD: Use container path directly or verify in container
LOCAL_LD_DIR="/opt/prscs/ref/ldblk_1kg_eur"  # Path exists in container
log "Using LD reference: $LOCAL_LD_DIR (inside container)"

# OR: Verify it exists in container before using
docker run --rm "$CONTAINER_IMAGE" \
  bash -c "test -d /opt/prscs/ref/ldblk_1kg_eur" \
  || { log "ERROR: LD reference missing in container"; exit 13; }
```

### Comprehensive Logging

**Log parameters before execution:**
```bash
echo "================================================================"
echo "Running analysis step..."
echo "  Input file: $INPUT"
echo "  Output file: $OUTPUT"
echo "  Parameters: $PARAMS"
echo "  Threads: $THREADS"
echo "================================================================"

<command execution>

log "Step completed successfully"
```

**Capture and display errors:**
```bash
set +e
<command> 2>&1 | tee "$LOG_FILE"
EXIT_CODE=$?
set -e

if [ $EXIT_CODE -ne 0 ]; then
    log "ERROR: Command failed with exit code $EXIT_CODE"
    log "Last 50 lines of output:"
    tail -50 "$LOG_FILE"
    exit $EXIT_CODE
fi
```

### Common Pitfalls

**1. Function return values vs side effects**
```bash
# BAD: Ignores return value
snp_readBed(bedfile = bed, backingfile = backing)
obj <- snp_attach(paste0(backing, ".rds"))  # May be wrong path!

# GOOD: Use return value
rds_path <- snp_readBed(bedfile = bed, backingfile = backing)
obj <- snp_attach(rds_path)  # Use actual returned path
```

**2. Commands that fail in strict mode**
```bash
# BAD: shopt returns 1 if option unset, fails with -e
SHOPT_STATE=$(shopt -p nullglob)

# GOOD: Handle expected exit code
SHOPT_STATE=$(shopt -p nullglob || echo "shopt -u nullglob")
```

**3. Tool-specific parameter formats**
```bash
# BAD: Assumes tool accepts "auto" as string
--phi=auto  # PRS-CS doesn't accept this

# GOOD: Check tool documentation
if [[ "$mode" == "auto" ]]; then
    phi_arg=""  # Omit parameter for auto mode
else
    phi_arg="--phi=${value}"  # Pass specific value
fi
```

### Debugging Failed Jobs

When a job fails:

1. **Check the trap output** - shows exact line and command that failed
2. **Verify resource configuration** - CPUs, memory, thread env vars
3. **Check file paths** - host vs container, existence assertions
4. **Review tool documentation** - parameter formats, return values
5. **Test locally** - use Docker with fixture data to reproduce
6. **Iterate** - fix, redeploy, test immediately

### Local Testing with Fixtures

Create minimal test data for local Docker debugging:
```bash
# Create fixtures directory
mkdir -p jobs/NN_job_name/fixtures/

# Add synthetic test data (small files)
# - 5-10 samples
# - 10-100 SNPs
# - Representative of real data structure

# Test in Docker locally
docker run --rm \
    -v $(pwd)/fixtures:/work \
    -w /work \
    <container> \
    <command>
```

Following these guidelines ensures jobs fail loudly with actionable error messages, not silently with cryptic logs.
