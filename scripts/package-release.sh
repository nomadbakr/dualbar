#!/usr/bin/env bash
# Builds Dualbar.app (release, arm64), runs --self-test, and packages:
#   dist/Dualbar-<version>-macos-arm64.zip
#   dist/Dualbar-<version>-macos-arm64.zip.sha256
#
# Usage:
#   ./scripts/package-release.sh            # Defaults to v1.0.0 (from Info.plist)
#   ./scripts/package-release.sh v1.0.0     # Explicit version tag

set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly DIST_DIR="$PROJECT_ROOT/dist"
readonly APP_BUNDLE="$DIST_DIR/Dualbar.app"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  echo "Usage: $(basename "$0") [vX.Y.Z]"
  exit 0
fi

RAW_VERSION="${1:-}"
if [[ -z "$RAW_VERSION" ]]; then
  PLIST_VER="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PROJECT_ROOT/Resources/Info.plist")"
  RAW_VERSION="v${PLIST_VER}"
fi

# Ensure leading 'v' prefix (e.g. v1.0.0).
if [[ "$RAW_VERSION" != v* ]]; then
  VERSION_TAG="v${RAW_VERSION}"
else
  VERSION_TAG="$RAW_VERSION"
fi

readonly ZIP_NAME="Dualbar-${VERSION_TAG}-macos-arm64.zip"
readonly SHA_NAME="${ZIP_NAME}.sha256"
readonly ZIP_PATH="$DIST_DIR/$ZIP_NAME"
readonly SHA_PATH="$DIST_DIR/$SHA_NAME"

cd "$PROJECT_ROOT"

"$SCRIPT_DIR/build-app.sh"

echo "[verify] Running built-in self-test suite..."
"$APP_BUNDLE/Contents/MacOS/Dualbar" --self-test

echo "[package] Creating '$ZIP_PATH'..."
if [[ -f "$ZIP_PATH" ]]; then
  mv -f "$ZIP_PATH" "/tmp/${ZIP_NAME}.prev"
fi
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "[checksum] Writing and verifying '$SHA_PATH'..."
(
  cd "$DIST_DIR"
  shasum -a 256 "$ZIP_NAME" > "$SHA_NAME"
  shasum -a 256 -c "$SHA_NAME"
)

echo "Release artifacts ready:"
echo "  $ZIP_PATH"
echo "  $SHA_PATH"
