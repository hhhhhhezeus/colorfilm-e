#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT="$SCRIPT_DIR/LumaMeter.xcodeproj"
SCHEME="ColorFilm E"
APP_NAME="ColorFilm E.app"
OUT_DIR="$REPO_ROOT/dist"

if [[ ! -d "$PROJECT" ]]; then
  echo "ERROR: $PROJECT not found."
  echo "Run: bash ios/setup-mac.sh"
  exit 1
fi

DEFAULT_VERSION="$(grep -E '^[[:space:]]*MARKETING_VERSION:' "$SCRIPT_DIR/project.yml" | head -n 1 | sed -E 's/.*"[[:space:]]*([^"]+)[[:space:]]*".*/\1/' || true)"
VERSION="${1:-${DEFAULT_VERSION:-1.0.0}}"
if [[ -z "$VERSION" ]]; then
  VERSION="1.0.0"
fi

WORK_DIR="$(mktemp -d -t colorfilm-e-ipa.XXXXXX)"
trap 'rm -rf "$WORK_DIR"' EXIT

OUT_IPA="$OUT_DIR/ColorFilm-E-v${VERSION}.ipa"
OUT_SHA="${OUT_IPA}.sha256"

echo "==> 1/5 Building unsigned Release arm64 device app ($SCHEME v$VERSION)..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$WORK_DIR/DerivedData" \
  ARCHS=arm64 \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  PROVISIONING_PROFILE_SPECIFIER="" \
  build

BUILT_APP="$WORK_DIR/DerivedData/Build/Products/Release-iphoneos/$APP_NAME"
if [[ ! -d "$BUILT_APP" ]]; then
  echo "ERROR: Built app not found at $BUILT_APP"
  exit 1
fi

echo "==> 2/5 Staging app into Payload/ and stripping any signing residuals..."
APP_STAGE="$WORK_DIR/stage/Payload/$APP_NAME"
mkdir -p "$WORK_DIR/stage/Payload"
ditto "$BUILT_APP" "$APP_STAGE"
rm -rf "$APP_STAGE/_CodeSignature" "$APP_STAGE/embedded.mobileprovision" "$APP_STAGE/SC_Info"
find "$APP_STAGE" -name '.DS_Store' -delete

echo "==> 3/5 Verifying device binary, Info.plist, and spectral resources..."
BINARY_PATH="$APP_STAGE/ColorFilm E"
ARCH_INFO="$(file "$BINARY_PATH")"
echo "Binary: $ARCH_INFO"
if [[ "$ARCH_INFO" != *"Mach-O 64-bit executable arm64"* ]]; then
  echo "ERROR: Expected Mach-O 64-bit arm64 device executable."
  exit 1
fi

PLATFORM_NAME="$(plutil -extract DTPlatformName raw "$APP_STAGE/Info.plist")"
if [[ "$PLATFORM_NAME" != "iphoneos" ]]; then
  echo "ERROR: Expected DTPlatformName=iphoneos, got $PLATFORM_NAME"
  exit 1
fi

for req in \
  "ModelData/HanatosTables.f64" \
  "ModelData/HanatosSpectra.f16" \
  "ModelData/StockProfiles.json" \
  "ModelData/edgeTapes.bin" \
  "ModelData/FilmPipeline.metalSource" \
  "hasselblad_shutter.m4a"; do
  if [[ ! -f "$APP_STAGE/$req" ]]; then
    echo "ERROR: Missing required bundle resource: $req"
    exit 1
  fi
done

if [[ -e "$APP_STAGE/_CodeSignature" || -e "$APP_STAGE/embedded.mobileprovision" ]]; then
  echo "ERROR: Residual signing artifact detected inside staged app!"
  exit 1
fi

echo "==> 4/5 Packaging $OUT_IPA..."
mkdir -p "$OUT_DIR"
rm -f "$OUT_IPA" "$OUT_SHA"
(
  cd "$WORK_DIR/stage"
  zip -qr -y "$OUT_IPA" Payload
)

echo "==> 5/5 Generating and verifying SHA-256 checksum..."
(
  cd "$OUT_DIR"
  shasum -a 256 "$(basename "$OUT_IPA")" > "$(basename "$OUT_SHA")"
  shasum -a 256 -c "$(basename "$OUT_SHA")"
)

SIZE_HUMAN="$(ls -lh "$OUT_IPA" | awk '{print $5}')"
SHA_VALUE="$(awk '{print $1}' "$OUT_SHA")"

echo ""
echo "Done!"
echo "  IPA     : $OUT_IPA ($SIZE_HUMAN)"
echo "  SHA-256 : $SHA_VALUE"
echo "  Checksum: $OUT_SHA"
echo "  Platform: $PLATFORM_NAME (arm64, unsigned for re-signing via Sideloadly/AltStore)"
