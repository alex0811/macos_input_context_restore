#!/bin/bash
set -e

APP_NAME="InputContextRestore"
BUNDLE_ID="com.inputcontextrestore"
BUILD_DIR=".build/release"
APP_DIR="build/${APP_NAME}.app"
CONTENTS_DIR="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "Building release binary..."
swift build -c release

echo "Creating app bundle..."
rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${BUILD_DIR}/${APP_NAME}" "${MACOS_DIR}/${APP_NAME}"
cp Sources/Info.plist "${CONTENTS_DIR}/Info.plist"

# Sign with ad-hoc signature
codesign --force --sign - "${APP_DIR}"

echo ""
echo "Done: ${APP_DIR}"
echo ""
echo "Run:  open ${APP_DIR}"
echo ""
echo "To grant Accessibility permission:"
echo "  System Settings → Privacy & Security → Accessibility → add ${APP_NAME}"
