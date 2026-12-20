#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
picker="$root/tools/ios/Picker"
out="$root/build-picker"
mkdir -p "$out"
scratch="$(mktemp -d "$out/build.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT

xcrun swiftc "$picker/Catalog.swift" "$picker/VerifyCatalog.swift" -o "$scratch/verify-catalog"
"$scratch/verify-catalog" "$@"

xcodebuild -project "$picker/Picker.xcodeproj" -target FullDexPicker -configuration Release \
    -sdk iphoneos -arch arm64 SYMROOT="$scratch/products" OBJROOT="$scratch/objects" CODE_SIGNING_ALLOWED=NO build
app="$scratch/products/Release-iphoneos/FullDexPicker.app"
meta="$app/Metadata.appintents/extract.actionsdata"
test -s "$meta"
for token in FullDexGameURLIntent FullDexGame FullDexGameQuery; do
    grep -aq "$token" "$meta"
done
xcrun lipo -verify_arch arm64 "$app/FullDexPicker"
xcrun vtool -show-build "$app/FullDexPicker"
mkdir "$scratch/Payload"
cp -R "$app" "$scratch/Payload/"
codesign --force --sign - --timestamp=none "$scratch/Payload/FullDexPicker.app"
codesign --verify --strict --verbose=2 "$scratch/Payload/FullDexPicker.app"
(cd "$scratch" && zip -qry FullDex-Picker.ipa Payload && unzip -tq FullDex-Picker.ipa)
cp "$scratch/FullDex-Picker.ipa" "$out/FullDex-Picker.ipa"
(cd "$out" && shasum -a 256 FullDex-Picker.ipa > SHA256SUMS.txt)
