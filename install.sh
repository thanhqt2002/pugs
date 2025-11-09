#!/bin/bash

# PUGS Installation Script
# This script sets up the complete conda environment and installs all dependencies

set -e  # Exit on any error

echo "=========================================="
echo "PUGS Environment Setup"
echo "=========================================="
echo ""

# Check if conda is available
if ! command -v conda &> /dev/null; then
    echo "ERROR: conda is not installed or not in PATH"
    echo "Please install conda/miniconda first: https://docs.conda.io/en/latest/miniconda.html"
    exit 1
fi

# Check if git submodules are initialized
if [ ! -d "submodules/diff-gaussian-rasterization" ]; then
    echo "Initializing git submodules..."
    git submodule update --init --recursive
    echo "✓ Git submodules initialized"
else
    echo "✓ Git submodules already initialized"
fi

echo ""

# Step 1: Create conda environment
echo "Step 1: Creating conda environment from environment.yml..."
if conda env list | grep -q "^pugs "; then
    echo "  Environment 'pugs' already exists. Removing it first..."
    conda env remove -n pugs -y
fi

conda env create -f environment.yml
echo "✓ Conda environment created"
echo ""

# Step 2: Set up environment activation scripts
echo "Step 2: Setting up environment activation scripts..."

# Find conda environment path
CONDA_BASE=$(conda info --base)
ENV_PATH="$CONDA_BASE/envs/pugs"

if [ ! -d "$ENV_PATH" ]; then
    echo "ERROR: Environment 'pugs' not found at $ENV_PATH"
    exit 1
fi

# Create activation script directories
mkdir -p "$ENV_PATH/etc/conda/activate.d"
mkdir -p "$ENV_PATH/etc/conda/deactivate.d"

# Create activation script
cat > "$ENV_PATH/etc/conda/activate.d/env_vars.sh" << 'EOF'
#!/bin/bash
export CUDA_HOME_OLD="${CUDA_HOME:-}"
export CUDACXX_OLD="${CUDACXX:-}"
export LD_PRELOAD_OLD="${LD_PRELOAD:-}"
export CUDA_HOME="$CONDA_PREFIX"
export CUDACXX="$CONDA_PREFIX/bin/nvcc"
export LD_PRELOAD="$CONDA_PREFIX/lib/libcblas.so.3"
EOF

# Create deactivation script
cat > "$ENV_PATH/etc/conda/deactivate.d/env_vars.sh" << 'EOF'
#!/bin/bash
export CUDA_HOME="$CUDA_HOME_OLD"
export CUDACXX="$CUDACXX_OLD"
export LD_PRELOAD="$LD_PRELOAD_OLD"
unset CUDA_HOME_OLD CUDACXX_OLD LD_PRELOAD_OLD
EOF

# Make scripts executable
chmod +x "$ENV_PATH/etc/conda/activate.d/env_vars.sh"
chmod +x "$ENV_PATH/etc/conda/deactivate.d/env_vars.sh"

echo "✓ Activation scripts created"
echo ""

# Step 3: Install pip requirements
echo "Step 3: Installing Python packages from requirements.txt..."
if [ ! -f "requirements.txt" ]; then
    echo "ERROR: requirements.txt not found!"
    exit 1
fi

# Set environment variables for CUDA compilation
export CUDA_HOME="$ENV_PATH"
export CUDACXX="$ENV_PATH/bin/nvcc"
export LD_LIBRARY_PATH="$ENV_PATH/lib:$LD_LIBRARY_PATH"
export LD_PRELOAD="$ENV_PATH/lib/libcblas.so.3"

# Use pip from the environment
"$ENV_PATH/bin/pip" install -r requirements.txt
echo "✓ All packages installed"
echo ""

# Step 4: Verify installation
echo "Step 4: Verifying installation..."
"$ENV_PATH/bin/python" -c "import torch; assert torch.cuda.is_available(), 'PyTorch CUDA not available'; print('  ✓ PyTorch CUDA:', torch.version.cuda)" || {
    echo "  ✗ PyTorch CUDA verification failed"
    exit 1
}

"$ENV_PATH/bin/python" -c "import open3d as o3d; print('  ✓ Open3D:', o3d.__version__)" || {
    echo "  ✗ Open3D import failed"
    exit 1
}

"$ENV_PATH/bin/python" -c "from diff_gaussian_rasterization import GaussianRasterizer; print('  ✓ diff_gaussian_rasterization: OK')" || {
    echo "  ✗ diff_gaussian_rasterization import failed"
    exit 1
}

echo ""
echo "=========================================="
echo "Installation Complete! ✓"
echo "=========================================="
echo ""
echo "To activate the environment, run:"
echo "  conda activate pugs"
echo ""
echo "The environment variables (CUDA_HOME, etc.) will be set automatically."
echo ""

