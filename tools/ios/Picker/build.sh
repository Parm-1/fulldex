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
test "$(xcrun lipo -archs "$app/FullDexPicker")" = arm64
xcrun vtool -show-build "$app/FullDexPicker"
mkdir "$scratch/Payload"
cp -R "$app" "$scratch/Payload/"
app="$scratch/Payload/FullDexPicker.app"

write_icon() {
    sips -s format png -z "$1" "$1" "$root/docs/fulldex-icon.png" --out "$app/$2.png" >/dev/null
}
write_icon 120 AppIcon60x60@2x
write_icon 180 AppIcon60x60@3x
write_icon 76 'AppIcon76x76~ipad'
write_icon 152 'AppIcon76x76@2x~ipad'
write_icon 167 'AppIcon83.5x83.5@2x~ipad'

/usr/libexec/PlistBuddy \
    -c 'Add :CFBundleIcons dict' \
    -c 'Add :CFBundleIcons:CFBundlePrimaryIcon dict' \
    -c 'Add :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconFiles array' \
    -c 'Add :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconFiles:0 string AppIcon60x60' \
    -c 'Add :CFBundleIcons~ipad dict' \
    -c 'Add :CFBundleIcons~ipad:CFBundlePrimaryIcon dict' \
    -c 'Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles array' \
    -c 'Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles:0 string AppIcon60x60' \
    -c 'Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles:1 string AppIcon76x76' \
    -c 'Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles:2 string AppIcon83.5x83.5' \
    "$app/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
(cd "$scratch" && zip -qry FullDex-Picker.ipa Payload && unzip -tq FullDex-Picker.ipa)
cp "$scratch/FullDex-Picker.ipa" "$out/FullDex-Picker.ipa"
(cd "$out" && shasum -a 256 FullDex-Picker.ipa > SHA256SUMS.txt)
