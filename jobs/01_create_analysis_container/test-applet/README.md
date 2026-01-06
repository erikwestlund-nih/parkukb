# Container Smoke Test Applet

DNAnexus applet to verify the parkukb analysis container works correctly on the UK Biobank platform.

## Purpose

This applet:
1. Pulls the specified container image from GHCR
2. Runs built-in smoke tests
3. Extracts and saves package manifest (SBOM)
4. Tests R functionality
5. Verifies genomics tools
6. Confirms parallel processing configuration

## Usage

### Build and Upload Applet

```bash
# From this directory
dx build -f test-applet/

# Or from project root
cd jobs/01_create_analysis_container
dx build -f test-applet/
```

### Run Test

```bash
# Run with default container image
dx run parkukb_container_smoke_test

# Run with specific version
dx run parkukb_container_smoke_test \
  -icontainer_image="ghcr.io/jhbiostatcenter/parkukb-analysis:2.0"

# Run and wait for completion
dx run parkukb_container_smoke_test --wait
```

### Monitor Job

```bash
# Get job ID from previous command
JOB_ID="job-xxxxx"

# Watch job progress
dx watch $JOB_ID

# View logs
dx watch $JOB_ID --get-stdout
dx watch $JOB_ID --get-stderr
```

### Download Results

```bash
# List outputs
dx ls

# Download all outputs
dx download parkukb_container_smoke_test-*

# Download specific files
dx download smoke_test_*.log
dx download package_manifest.csv
dx download system_info.txt
```

## Outputs

### test_results (*.log)
Complete log of all smoke tests with timestamps and results.

### package_manifest (*.csv)
Software Bill of Materials (SBOM) listing all R packages and versions installed in the container.

### system_info (*.txt)
System information including:
- Host configuration (CPU, memory)
- Docker version
- Container metadata
- Platform details

## Acceptance Criteria

A successful test run should show:
- ✓ Container pulls without errors
- ✓ All R packages load correctly
- ✓ External tools (plink2, liftOver, qctool) are accessible
- ✓ Basic R operations work (data manipulation, statistics)
- ✓ Genomics-specific functionality works
- ✓ Parallel processing is configured

## Instance Type

- **Default**: `mem1_ssd1_v2_x2` (2 cores, ~4GB RAM)
- **Cost**: ~£0.04/hour
- **Runtime**: ~5-10 minutes

## Network Access

This applet requires network access to pull the container image from GHCR.

## Integration with Build Pipeline

Add this test to your build pipeline:

```bash
# Ensure the latest applet build is uploaded
cd jobs/01_create_analysis_container/test-applet
dx build -f .

# Kick off the smoke test against a specific container tag
dx run parkukb_container_smoke_test \
  -icontainer_image="ghcr.io/jhbiostatcenter/parkukb-analysis:2.0" \
  --wait
```

This mirrors the manual workflow:
1. Build and upload the applet
2. Run the test with the chosen container version
3. Wait for completion
4. Download and verify results

## Troubleshooting

### Container Pull Fails

- **Check GHCR access**: Ensure the container image is public or credentials are configured
- **Verify image tag**: Ensure the tag exists in GHCR
- **Check network**: Confirm DNAnexus job has network access

### Smoke Tests Fail

- **Review test log**: Check `smoke_test_*.log` for specific errors
- **Verify R packages**: Review package_manifest.csv
- **Check dependencies**: Ensure all system dependencies built correctly

### Upload Errors

- **Check permissions**: Ensure adequate project permissions
- **Verify workspace**: Confirm correct DNAnexus project context

## Next Steps

After successful smoke test:
1. Tag container version as validated
2. Update `config.yml` with container image reference
3. Proceed with downstream GERS pipeline jobs
4. Document container version in acceptance criteria

## Reference

- Parent job: `jobs/01_create_analysis_container/`
- Container build: See `../build.sh`
- Container definition: See `../Dockerfile`
