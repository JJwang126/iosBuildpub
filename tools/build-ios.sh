#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p build
xcodebuild -version | tee build/toolchain.log
xcodebuild -project PokeCatch.xcodeproj -scheme PokeCatch \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  build 2>&1 | tee build/build.log

APP=build/DerivedData/Build/Products/Release-iphoneos/PokeCatch.app
test -d "$APP"
xcrun lipo -verify_arch arm64 "$APP/PokeCatch"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist")
PACKAGE_DIR=$(mktemp -d "$PWD/build/ipa.XXXXXX")
mkdir "$PACKAGE_DIR/Payload"
ditto "$APP" "$PACKAGE_DIR/Payload/PokeCatch.app"
IPA="$PWD/build/PokeCatch-v${VERSION}-unsigned.ipa"
ditto -c -k --keepParent "$PACKAGE_DIR/Payload" "$IPA"
unzip -t "$IPA"
(cd build && shasum -a 256 "$(basename "$IPA")" > SHA256SUMS.txt)
echo "Created: $IPA (unsigned; signing required before iPhone installation)"
