#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/image/Colendar.app"
exe="$app/Contents/MacOS/Colendar"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/colendar" dist
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -O -whole-module-optimization -module-name Colendar \
        -target "$arch-apple-macosx14.0" Sources/Colendar/*.swift -o "$work/$arch"
done
xcrun lipo -create "$work/arm64" "$work/x86_64" -output "$exe"
archs=$(xcrun lipo -archs "$exe")
for arch in arm64 x86_64; do
    [[ " $archs " == *" $arch "* ]] || { echo "Missing architecture: $arch" >&2; exit 1; }
done
cp Info.plist "$app/Contents/"
cp Integration/colendar/SKILL.md "$app/Contents/Resources/colendar/"
cp -R ThirdParty/lunar-javascript "$app/Contents/Resources/"
bash script/bundle_fonts.sh "$app"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
ln -s /Applications "$work/image/Applications"
dmg="Colendar-$version-universal.dmg"
hdiutil create -ov -format UDZO -fs HFS+ -volname Colendar -srcfolder "$work/image" "$work/$dmg"
hdiutil verify "$work/$dmg"
mv "$work/$dmg" dist/
(cd dist && shasum -a 256 "$dmg" > "$dmg.sha256")
