#!/bin/bash
# ROCm Boot Fix Script for AMD Strix Halo
# Fixes amdgpu blacklist issue and ensures ROCm loads at boot

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_status() { echo -e "${GREEN}[INFO]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

echo "=== ROCm Boot Fix Script ==="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    print_error "This script must be run as root (use sudo)"
    exit 1
fi

# Step 1: Remove the blacklist file
print_status "Step 1: Removing amdgpu blacklist..."
if [ -f /etc/modprobe.d/blacklist-amdgpu.conf ]; then
    rm /etc/modprobe.d/blacklist-amdgpu.conf
    print_status "Removed /etc/modprobe.d/blacklist-amdgpu.conf"
else
    print_warning "Blacklist file not found (already removed?)"
fi

# Step 2: Create amdgpu options config
print_status "Step 2: Creating amdgpu driver options..."
cat > /etc/modprobe.d/amdgpu.conf << 'EOF'
# AMD GPU driver options for Strix Halo
# Enable display core
options amdgpu dc=1
# Enable dynamic power management
options amdgpu dpm=1
# Disable legacy GPU support (not needed for Strix Halo)
options amdgpu si_support=0
options amdgpu cik_support=0
EOF
print_status "Created /etc/modprobe.d/amdgpu.conf"

# Step 3: Ensure amdgpu loads at boot
print_status "Step 3: Configuring amdgpu to load at boot..."
cat > /etc/modules-load.d/amdgpu.conf << 'EOF'
# Load AMD GPU driver at boot for ROCm support
amdgpu
EOF
print_status "Created /etc/modules-load.d/amdgpu.conf"

# Step 4: Update initramfs
print_status "Step 4: Updating initramfs (this may take a moment)..."
update-initramfs -u
print_status "Initramfs updated"

# Step 5: Load the module now
print_status "Step 5: Loading amdgpu module now..."
if lsmod | grep -q "^amdgpu"; then
    print_warning "amdgpu already loaded"
else
    modprobe amdgpu
    sleep 2
    if lsmod | grep -q "^amdgpu"; then
        print_status "amdgpu module loaded successfully"
    else
        print_error "Failed to load amdgpu module"
        print_warning "Check dmesg for errors: sudo dmesg | grep -i amdgpu"
    fi
fi

# Step 6: Verify devices
print_status "Step 6: Verifying GPU devices..."
echo ""

if [ -e /dev/kfd ]; then
    print_status "/dev/kfd exists - ROCm compute support available"
    ls -la /dev/kfd
else
    print_error "/dev/kfd not found - ROCm compute may not work"
fi

echo ""
if ls /dev/dri/render* 2>/dev/null; then
    print_status "Render nodes found:"
    ls -la /dev/dri/render*
else
    print_warning "No render nodes found"
fi

echo ""
print_status "Loaded amdgpu modules:"
lsmod | grep amdgpu || print_warning "amdgpu not in lsmod"

# Step 7: Test ROCm
echo ""
print_status "Step 7: Testing ROCm..."
if command -v rocminfo &> /dev/null; then
    echo ""
    rocminfo 2>&1 | head -40
else
    print_warning "rocminfo not found in PATH"
fi

# Final summary
echo ""
echo "=== Summary ==="
print_status "Configuration changes applied:"
echo "  - Removed: /etc/modprobe.d/blacklist-amdgpu.conf"
echo "  - Created: /etc/modprobe.d/amdgpu.conf"
echo "  - Created: /etc/modules-load.d/amdgpu.conf"
echo "  - Updated: initramfs"
echo ""

if [ -e /dev/kfd ]; then
    print_status "ROCm should now work! Test with: rocminfo"
else
    print_warning "ROCm may require a reboot to fully initialize"
    echo ""
    echo "After reboot, verify with:"
    echo "  lsmod | grep amdgpu"
    echo "  ls -la /dev/kfd"
    echo "  rocminfo"
fi

echo ""
print_status "Done!"
