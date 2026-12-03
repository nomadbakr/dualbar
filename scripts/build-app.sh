#!/usr/bin/env bash
# Builds a release binary and packages a native macOS menu bar bundle at:
#   dist/Claude Profiles.app
#
# Usage:
#   ./scripts/build-app.sh              # Build dist/Claude Profiles.app
#   ./scripts/build-app.sh --install    # Build and copy to ~/Applications/Claude Profiles.app
#   ./scripts/build-app.sh --open       # Build and launch dist/Claude Profiles.app

set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly APP_NAME="Claude Profiles"
readonly EXECUTABLE_NAME="ClaudeProfiles"
readonly DIST_DIR="$PROJECT_ROOT/dist"
readonly APP_BUNDLE="$DIST_DIR/$APP_NAME.app"

INSTALL_TO_USER_APPS=false
OPEN_AFTER_BUILD=false

for arg in "$@"; do
  case "$arg" in
    --install)
      INSTALL_TO_USER_APPS=true
      ;;
    --open)
      OPEN_AFTER_BUILD=true
      ;;
    -h|--help)
      echo "Usage: $(basename "$0") [--install] [--open]"
      exit 0
      ;;
    *)
      echo "Error: Unknown option '$arg'." >&2
      exit 1
      ;;
  esac
done

cd "$PROJECT_ROOT"

echo "[1/4] Building $EXECUTABLE_NAME (release, arm64)..."
swift build --disable-sandbox -c release

BIN_PATH="$(swift build --disable-sandbox -c release --show-bin-path)/$EXECUTABLE_NAME"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Error: Expected release binary at '$BIN_PATH' was not found." >&2
  exit 1
fi

echo "[2/4] Assembling '$APP_BUNDLE'..."
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$EXECUTABLE_NAME"
chmod 755 "$APP_BUNDLE/Contents/MacOS/$EXECUTABLE_NAME"
cp "$PROJECT_ROOT/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
printf "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

if [[ -f "$PROJECT_ROOT/Resources/AppIcon.icns" ]]; then
  cp "$PROJECT_ROOT/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

plutil -lint "$APP_BUNDLE/Contents/Info.plist" >/dev/null

echo "[3/4] Ad-hoc signing '$APP_BUNDLE'..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --verbose=1 "$APP_BUNDLE"

echo "[4/4] Ready -> $APP_BUNDLE"

if [[ "$INSTALL_TO_USER_APPS" == true ]]; then
  USER_APPS="$HOME/Applications"
  mkdir -p "$USER_APPS"
  DEST_APP="$USER_APPS/$APP_NAME.app"
  if [[ -d "$DEST_APP" ]]; then
    # Move any older user-installed bundle to Trash instead of running destructive rm.
    osascript -e "tell application \"Finder\" to delete POSIX file \"$DEST_APP\"" >/dev/null
  fi
  ditto "$APP_BUNDLE" "$DEST_APP"
  echo "Installed -> $DEST_APP"
  if [[ "$OPEN_AFTER_BUILD" == true ]]; then
    open "$DEST_APP"
  fi
elif [[ "$OPEN_AFTER_BUILD" == true ]]; then
  open "$APP_BUNDLE"
fi
