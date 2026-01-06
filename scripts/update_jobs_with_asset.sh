#!/bin/bash
# Update dxapp.json files to use the DNAnexus asset instead of GHCR pulls
# Usage: ./scripts/update_jobs_with_asset.sh [--version 2.4]

set -e

VERSION="${1:-2.4}"

echo "================================================================"
echo "Update Jobs to Use DNAnexus Asset"
echo "================================================================"
echo "Container version: ${VERSION}"
echo ""

# Update Job 07 (PRSice2)
echo "Updating Job 07 (PRSice2)..."
python3 << EOF
import json

with open('jobs/07_rebuild_prsice2_job/dxapp.json', 'r') as f:
    config = json.load(f)

config['assetDepends'] = [{
    "project": "project-Gy94B3jJzG9B3Kx56Q8y60Ff",
    "folder": "/docker_assets/",
    "name": "ghcr.io/jhbiostatcenter/parkukb-analysis:${VERSION}",
    "version": "0.0.1"
}]

with open('jobs/07_rebuild_prsice2_job/dxapp.json', 'w') as f:
    json.dump(config, f, indent=2)
    f.write('\n')
EOF

# Update Job 08 (LDpred2)
echo "Updating Job 08 (LDpred2)..."
python3 << EOF
import json

with open('jobs/08_rebuild_ldpred2_job/dxapp.json', 'r') as f:
    config = json.load(f)

config['assetDepends'] = [{
    "project": "project-Gy94B3jJzG9B3Kx56Q8y60Ff",
    "folder": "/docker_assets/",
    "name": "ghcr.io/jhbiostatcenter/parkukb-analysis:${VERSION}",
    "version": "0.0.1"
}]

with open('jobs/08_rebuild_ldpred2_job/dxapp.json', 'w') as f:
    json.dump(config, f, indent=2)
    f.write('\n')
EOF

# Update Job 09 (Lassosum)
echo "Updating Job 09 (Lassosum)..."
python3 << EOF
import json

with open('jobs/09_rebuild_lassosum_job/dxapp.json', 'r') as f:
    config = json.load(f)

config['assetDepends'] = [{
    "project": "project-Gy94B3jJzG9B3Kx56Q8y60Ff",
    "folder": "/docker_assets/",
    "name": "ghcr.io/jhbiostatcenter/parkukb-analysis:${VERSION}",
    "version": "0.0.1"
}]

with open('jobs/09_rebuild_lassosum_job/dxapp.json', 'w') as f:
    json.dump(config, f, indent=2)
    f.write('\n')
EOF

# Update Job 10 (PRS-CS)
echo "Updating Job 10 (PRS-CS)..."
python3 << EOF
import json

with open('jobs/10_rebuild_prscs_job/dxapp.json', 'r') as f:
    config = json.load(f)

config['assetDepends'] = [{
    "project": "project-Gy94B3jJzG9B3Kx56Q8y60Ff",
    "folder": "/docker_assets/",
    "name": "ghcr.io/jhbiostatcenter/parkukb-analysis:${VERSION}",
    "version": "0.0.1"
}]

with open('jobs/10_rebuild_prscs_job/dxapp.json', 'w') as f:
    json.dump(config, f, indent=2)
    f.write('\n')
EOF

echo ""
echo "================================================================"
echo "All jobs updated successfully!"
echo "================================================================"
echo ""
echo "Asset reference added:"
echo "  project: project-Gy94B3jJzG9B3Kx56Q8y60Ff"
echo "  folder: /docker_assets/"
echo "  name: ghcr.io/jhbiostatcenter/parkukb-analysis:${VERSION}"
echo "  version: 0.0.1"
echo ""
echo "The docker pull lines in the run scripts will still execute,"
echo "but DNAnexus will use the cached asset instead of pulling from GHCR."
echo ""
echo "Next steps:"
echo "  1. Review the changes: git diff jobs/*/dxapp.json"
echo "  2. Redeploy jobs:"
echo "     source .venv/bin/activate"
echo "     cd jobs/07_rebuild_prsice2_job && dx build -f ."
echo "     cd ../08_rebuild_ldpred2_job && dx build -f ."
echo "     cd ../09_rebuild_lassosum_job && dx build -f ."
echo "     cd ../10_rebuild_prscs_job && dx build -f ."
echo "  3. Run smoke tests:"
echo "     cd ../.."
echo "     ./scripts/smoke_test_jobs_8_9_10.sh"
