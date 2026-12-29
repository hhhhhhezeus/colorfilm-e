#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/share/xcodegen/bin:$HOME/.local/bin:$SCRIPT_DIR/.build/xcodegen/bin:$PATH"

echo "==> 1/3 Running Swift optics unit tests (LumaMeterCore)..."
swift test

echo "==> 2/3 Checking XcodeGen..."
if ! command -v xcodegen >/dev/null 2>&1; then
  if [[ "${1:-}" == "--install" ]]; then
    if command -v brew >/dev/null 2>&1; then
      echo "Installing xcodegen via Homebrew..."
      brew install xcodegen
    else
      echo "Homebrew not found. Installing official XcodeGen release binary..."
      TMP_ZIP="$(mktemp -t xcodegen.XXXXXX.zip)"
      TMP_DIR="$(mktemp -d -t xcodegen.XXXXXX)"
      trap 'rm -rf "$TMP_ZIP" "$TMP_DIR"' EXIT
      curl -fsSL "https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip" -o "$TMP_ZIP"
      unzip -q "$TMP_ZIP" -d "$TMP_DIR"
      SRC_ROOT="$(dirname "$(dirname "$(find "$TMP_DIR" -type f -name xcodegen | head -n 1)")")"
      if [[ -z "$SRC_ROOT" || ! -x "$SRC_ROOT/bin/xcodegen" ]]; then
        echo "Failed to locate bin/xcodegen inside downloaded archive."
        exit 1
      fi
      if mkdir -p "$HOME/.local/share" "$HOME/.local/bin" 2>/dev/null && [[ -w "$HOME/.local/share" && -w "$HOME/.local/bin" ]]; then
        rm -rf "$HOME/.local/share/xcodegen"
        mv "$SRC_ROOT" "$HOME/.local/share/xcodegen"
        ln -sf "$HOME/.local/share/xcodegen/bin/xcodegen" "$HOME/.local/bin/xcodegen"
        echo "Installed xcodegen to $HOME/.local/share/xcodegen"
      else
        mkdir -p "$SCRIPT_DIR/.build"
        rm -rf "$SCRIPT_DIR/.build/xcodegen"
        mv "$SRC_ROOT" "$SCRIPT_DIR/.build/xcodegen"
        echo "Installed xcodegen to $SCRIPT_DIR/.build/xcodegen"
      fi
    fi
  else
    echo "xcodegen not found. Run: brew install xcodegen"
    echo "Or re-run this script with: bash ios/setup-mac.sh --install"
    exit 1
  fi
fi

echo "==> 3/3 Generating LumaMeter.xcodeproj..."
TEAM_FILE="$SCRIPT_DIR/.team_id"
PBX_FILE="$SCRIPT_DIR/LumaMeter.xcodeproj/project.pbxproj"
if [[ ! -f "$TEAM_FILE" && -f "$PBX_FILE" ]]; then
  EXISTING_TEAM="$(grep -m1 -oE 'DEVELOPMENT_TEAM = [A-Z0-9]{10};' "$PBX_FILE" | sed -E 's/.*= ([A-Z0-9]{10});/\1/' || true)"
  if [[ -n "$EXISTING_TEAM" ]]; then
    echo "$EXISTING_TEAM" > "$TEAM_FILE"
  fi
fi

xcodegen generate

if [[ -f "$TEAM_FILE" && -f "$PBX_FILE" ]]; then
  TEAM_ID="$(tr -d '[:space:]' < "$TEAM_FILE")"
  if [[ "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]; then
    TEAM_ID="$TEAM_ID" PBX_FILE="$PBX_FILE" python3 - <<'PY'
import os, re
pbx_path = os.environ["PBX_FILE"]
team_id = os.environ["TEAM_ID"]
with open(pbx_path, "r", encoding="utf-8") as f:
    text = f.read()
if "DEVELOPMENT_TEAM =" not in text:
    updated = re.sub(
        r"(CODE_SIGN_STYLE = Automatic;\n)",
        rf"\1\t\t\t\tDEVELOPMENT_TEAM = {team_id};\n",
        text,
    )
    if updated != text:
        with open(pbx_path, "w", encoding="utf-8") as f:
            f.write(updated)
        print(f"Restored DEVELOPMENT_TEAM = {team_id} into project.pbxproj")
PY
  fi
fi

echo ""
echo "Done! Next steps on Mac:"
echo "  1. open \"$SCRIPT_DIR/LumaMeter.xcodeproj\""
echo "  2. Choose the ColorFilm E scheme. In Signing & Capabilities, select your Apple ID Team."
echo "  3. Connect your iPhone via USB, select it as the run destination, and press Cmd+R."
echo "  4. On iPhone: Settings -> General -> VPN & Device Management -> Trust your developer certificate."
