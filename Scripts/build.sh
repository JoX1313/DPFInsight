#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out
rm -f out/DPFInsight.ipa
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
build() {
  xcodebuild -version
  bash Scripts/test_history.sh
  xcrun --sdk iphoneos --show-sdk-version
  for source in Tests/*.c; do
    xcrun --sdk macosx clang -std=c11 -Wall -Wextra -Werror Transport/*.c "$source" -o "$work/test"
    "$work/test"
  done
  plutil -lint Resources/PrivacyInfo.xcprivacy Resources/*.lproj/*.strings
  xcodebuild -project DPFInsight.xcodeproj -scheme DPFInsight \
    -configuration TestIPA -sdk iphoneos -destination 'generic/platform=iOS' \
    -derivedDataPath "$work/derived" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
    COMPILER_INDEX_STORE_ENABLE=NO build
  app="$work/derived/Build/Products/TestIPA-iphoneos/DPFInsight.app"
  xcrun lipo -verify_arch arm64 "$app/DPFInsight"
  xcrun vtool -show-build "$app/DPFInsight" > "$work/platform"
  grep -Eq 'platform[[:space:]]+IOS[[:space:]]*$' "$work/platform"
  python3 Scripts/package_ipa.py "$app" out/DPFInsight.ipa
  shasum -a 256 out/DPFInsight.ipa
}
exec > >(tee out/build.log) 2>&1
build
