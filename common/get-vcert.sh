#!/bin/bash
# Downloads and installs vCert release from the official Venafi vCert releases page.
# NOTE: This script assumes linux OS 64-bit, and that curl, sha256sum/shasum, and unzip are available.
# Installs to ~/.local/bin by default (no root required).

# Pinned version for security and reproducibility
VCERT_VERSION="v5.13.4"

# Use /tmp for temp directory
TEMP=/tmp

# Install directory (user-writable, no root required)
INSTALL_DIR="${HOME}/.local/bin"

# Determine OS (this script should work on MacOS & Linux)
OS='UNKNOWN'
case $OSTYPE in
    darwin*) OS="darwin";;  # MacOS
    linux*) OS="linux";;    # Linux
esac

if [ "$OS" == "UNKNOWN" ]; then
    echo "ERROR: Running on unsupported OS. Linux/MacOS required."
    exit -1
fi


# Determine processor architecture and set TARGET download
TARGET=''
BINARY='vcert'
ARCH=$(uname -m)
case $ARCH in
    arm*) TARGET="${OS}_arm"; BINARY="${BINARY}_arm";;
    aarch64) TARGET="${OS}_arm"; BINARY="${BINARY}_arm";;
    x86) TARGET="${OS}86"; BINARY="${BINARY}86";;
    x86_64) TARGET="${OS}";;
    i686) TARGET="${OS}86"; BINARY="${BINARY}86";;
    i386) TARGET="${OS}86"; BINARY="${BINARY}86";;
esac

if [ ${TARGET} == '' ]; then
    echo "ERROR: Unsupported OS / Architecture: ${OS} / ${ARCH}"
    exit -2
fi

# SHA256 checksums for v5.13.4 release (from GitHub release assets)
declare -A CHECKSUMS
CHECKSUMS["darwin"]="37a3c562ce89ed1622d3204870b5f4b0a841fef3599f7ea71b42ba43d4087c9b"
CHECKSUMS["darwin_arm"]="4e44836c86badefa620fc3a4f1f925962ebc45582cb57ac5395543ac94922dc2"
CHECKSUMS["linux"]="a79f3d531d32811dd6426479abbe7bfaef98c90a96c2d816eeec4e37c2768e1d"
CHECKSUMS["linux86"]="539ffb1d38db5375d3f82ee021d64d2754e7c6ded94dda78bd35371df594e8fe"
CHECKSUMS["linux_arm"]="9045289c7ac0f4b42feac7149b86bf5895c32a6626133364d42545f9c19c41a1"

# Get the expected checksum for this target
EXPECTED_CHECKSUM="${CHECKSUMS[${TARGET}]}"
if [ -z "$EXPECTED_CHECKSUM" ]; then
    echo "ERROR: No checksum available for target: ${TARGET}"
    exit -3
fi

# Build release URL
RELEASE_URL="https://github.com/Venafi/vcert/releases/download/${VCERT_VERSION}/vcert_${VCERT_VERSION}_${TARGET}.zip"

# Get just the zip file name
VCERT_BASE_FILE="vcert_${VCERT_VERSION}_${TARGET}.zip"

# Extract the file name from the URL
ZIP_FILE_NAME=${TEMP}/${VCERT_BASE_FILE}

# ..and the base name of this vcert release
VCERT_BASE_NAME="vcert_${VCERT_VERSION}_${TARGET}"

echo ''
echo "------------- Downloading vcert ${VCERT_VERSION} -------------------"
# Download vcert
echo "Downloading vcert from: "
echo "  ${RELEASE_URL}"
curl -sL -o ${ZIP_FILE_NAME} ${RELEASE_URL}
if [ $? != 0 ]; then
    echo 'FAILED: Unable to download vcert. Check previous errors'
    exit -4
else
    echo '...success'
fi
echo '----------------------------------------------------------'

# Verify SHA256 checksum
echo ''
echo '------------- Verifying checksum -------------------------'
if command -v sha256sum &> /dev/null; then
    ACTUAL_CHECKSUM=$(sha256sum ${ZIP_FILE_NAME} | awk '{print $1}')
elif command -v shasum &> /dev/null; then
    ACTUAL_CHECKSUM=$(shasum -a 256 ${ZIP_FILE_NAME} | awk '{print $1}')
else
    echo 'ERROR: Neither sha256sum nor shasum found. Cannot verify checksum.'
    rm ${ZIP_FILE_NAME}
    exit -5
fi

if [ "${ACTUAL_CHECKSUM}" != "${EXPECTED_CHECKSUM}" ]; then
    echo "ERROR: Checksum verification failed!"
    echo "  Expected: ${EXPECTED_CHECKSUM}"
    echo "  Actual:   ${ACTUAL_CHECKSUM}"
    rm ${ZIP_FILE_NAME}
    exit -6
else
    echo "Checksum verified: ${ACTUAL_CHECKSUM}"
    echo '...success'
fi
echo '----------------------------------------------------------'

# Unzip the file
unzip -q -o ${ZIP_FILE_NAME} -d ${TEMP}/${VCERT_BASE_NAME}

# Clean up by removing the downloaded zip
rm $ZIP_FILE_NAME

# Create install directory if it doesn't exist
mkdir -p ${INSTALL_DIR}

# Move the executable to ~/.local/bin
mv ${TEMP}/${VCERT_BASE_NAME}/${BINARY} ${INSTALL_DIR}/vcert
chmod +x ${INSTALL_DIR}/vcert

# Finally cleanup the temp folder
rm -rf ${TEMP}/${VCERT_BASE_NAME}

# Check if ~/.local/bin is in PATH
if [[ ":$PATH:" != *":${INSTALL_DIR}:"* ]]; then
    echo ''
    echo 'WARNING: ~/.local/bin is not in your PATH!'
    echo "Add it to your shell profile with: export PATH=\"\${HOME}/.local/bin:\${PATH}\""
    echo ''
fi

# Run vcert -v to show version & test install
echo ''
echo '------------ Checking vcert Installation -----------------'
if command -v vcert &> /dev/null; then
    echo "output of 'vcert -v': $(vcert -v)"
    SUCCESS=$?
    echo '----------------------------------------------------------'

    if [ $SUCCESS == 0 ]; then
        echo "SUCCESS: ${BINARY} installed to ${INSTALL_DIR}/vcert"
    fi
else
    echo "vcert installed to ${INSTALL_DIR}/vcert but not in PATH"
    echo "Run: export PATH=\"\${HOME}/.local/bin:\${PATH}\""
    echo '----------------------------------------------------------'
fi