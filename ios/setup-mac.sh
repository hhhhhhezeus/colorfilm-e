#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "==> 1/3 Running Swift optics unit tests (LumaMeterCore)..."
swift test

echo "==> 2/3 Checking XcodeGen..."
if ! command -v xcodegen >/dev/null 2>&1; then
  if [[ "${1:-}" == "--install" ]] && command -v brew >/dev/null 2>&1; then
    echo "Installing xcodegen via Homebrew..."
    brew install xcodegen
  else
    echo "xcodegen not found. Run: brew install xcodegen"
    echo "Or re-run this script with: bash ios/setup-mac.sh --install"
    exit 1
  fi
fi

echo "==> 3/3 Generating LumaMeter.xcodeproj..."
xcodegen generate

echo ""
echo "Done! Next steps on Mac:"
echo "  1. open \"$SCRIPT_DIR/LumaMeter.xcodeproj\""
echo "  2. In Signing & Capabilities, select your Apple ID Team."
echo "  3. Connect your iPhone via USB, select it as the run destination, and press Cmd+R."
echo "  4. On iPhone: Settings -> General -> VPN & Device Management -> Trust your developer certificate."
