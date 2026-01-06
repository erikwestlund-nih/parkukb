#!/bin/bash
# Setup Python virtual environment with dx-toolkit on Linux
# Run this once on your Linux box before uploading containers

set -e

VENV_DIR="${1:-.venv}"

echo "================================================================"
echo "Setup DNAnexus Environment for Linux"
echo "================================================================"
echo "Virtual environment: ${VENV_DIR}"
echo ""

# Check prerequisites
if ! command -v python3 &> /dev/null; then
    echo "ERROR: python3 not found. Please install Python 3."
    exit 1
fi

if ! command -v docker &> /dev/null; then
    echo "ERROR: docker not found. Please install Docker."
    exit 1
fi

# Check if user can run docker without sudo
if ! docker ps &> /dev/null; then
    echo "ERROR: Cannot run docker without sudo."
    echo "Please add your user to the docker group:"
    echo "  sudo usermod -aG docker \$USER"
    echo "  newgrp docker"
    exit 1
fi

# Create virtual environment
echo "Creating virtual environment..."
python3 -m venv "${VENV_DIR}"

# Activate virtual environment
source "${VENV_DIR}/bin/activate"

# Upgrade pip
echo "Upgrading pip..."
pip install --upgrade pip

# Install dx-toolkit
echo "Installing dx-toolkit..."
pip install dxpy

# Install docker2aci
echo "Installing docker2aci..."
DOCKER2ACI_VERSION="v0.17.2"
DOCKER2ACI_URL="https://github.com/appc/docker2aci/releases/download/${DOCKER2ACI_VERSION}/docker2aci-${DOCKER2ACI_VERSION}.tar.gz"

mkdir -p ~/bin
curl -L "${DOCKER2ACI_URL}" | tar -xz -C /tmp
mv /tmp/docker2aci-${DOCKER2ACI_VERSION}/docker2aci ~/bin/
rm -rf /tmp/docker2aci-${DOCKER2ACI_VERSION}

# Add ~/bin to PATH if not already there
if [[ ":$PATH:" != *":$HOME/bin:"* ]]; then
    echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc
    export PATH="$HOME/bin:$PATH"
fi

echo ""
echo "================================================================"
echo "Environment setup complete!"
echo "================================================================"
echo ""
echo "To activate this environment:"
echo "  source ${VENV_DIR}/bin/activate"
echo ""
echo "To login to DNAnexus:"
echo "  dx login"
echo ""
echo "Then you can run:"
echo "  ./scripts/upload_container_asset.sh 2.4"
