#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="DellEmcFansController"
DISPLAY_NAME="Dell EMC Fans Controller"
BUNDLE_ID="com.zzccchen.DellEmcFansController.macos"
VERSION="1.0.3"
BUILD_NUMBER="2"

DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

BUNDLE_IPMITOOL=0
for arg in "$@"; do
    case "$arg" in
        --bundle-ipmitool)
            BUNDLE_IPMITOOL=1
            ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: $0 [--bundle-ipmitool]" >&2
            exit 1
            ;;
    esac
done

echo "==> Building ${APP_NAME} (release)..."
if [[ -z "${DEVELOPER_DIR:-}" && -d "/Applications/Xcode.app/Contents/Developer" ]]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi
cd "${ROOT_DIR}"
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE_PATH="${BIN_DIR}/${APP_NAME}"
if [[ ! -f "${EXECUTABLE_PATH}" ]]; then
    echo "Error: compiled binary not found at ${EXECUTABLE_PATH}" >&2
    exit 1
fi

echo "==> Creating macOS .app bundle at ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${EXECUTABLE_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

# Generate native macOS AppIcon.icns
TMP_ICON_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_ICON_DIR}"' EXIT

BASE_PNG="${TMP_ICON_DIR}/AppIcon-1024.png"
ICONSET_DIR="${TMP_ICON_DIR}/AppIcon.iconset"
mkdir -p "${ICONSET_DIR}"

echo "==> Generating AppIcon.icns..."
swift "${ROOT_DIR}/scripts/generate-icon.swift" "${BASE_PNG}"

for sz in 16 32 128 256 512; do
    sips -z "${sz}" "${sz}" "${BASE_PNG}" --out "${ICONSET_DIR}/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z "${sz2}" "${sz2}" "${BASE_PNG}" --out "${ICONSET_DIR}/icon_${sz}x${sz}@2x.png" >/dev/null
done

iconutil -c icns "${ICONSET_DIR}" -o "${RESOURCES_DIR}/AppIcon.icns"

# Optionally bundle local ipmitool if requested
if [[ "${BUNDLE_IPMITOOL}" -eq 1 ]]; then
    IPMI_BIN="$(command -v ipmitool || true)"
    if [[ -z "${IPMI_BIN}" && -x /opt/homebrew/bin/ipmitool ]]; then
        IPMI_BIN="/opt/homebrew/bin/ipmitool"
    elif [[ -z "${IPMI_BIN}" && -x /usr/local/bin/ipmitool ]]; then
        IPMI_BIN="/usr/local/bin/ipmitool"
    fi

    if [[ -n "${IPMI_BIN}" ]]; then
        echo "==> Bundling ipmitool from ${IPMI_BIN}..."
        cp "${IPMI_BIN}" "${RESOURCES_DIR}/ipmitool"
        chmod +x "${RESOURCES_DIR}/ipmitool"
    else
        echo "Warning: --bundle-ipmitool specified, but ipmitool was not found on this machine." >&2
    fi
fi

# Write Info.plist
cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>${DISPLAY_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${DISPLAY_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "==> Done! App bundle created at:"
echo "    ${APP_BUNDLE}"
