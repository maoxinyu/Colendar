#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/dist/Colendar.app"
swift build --build-system native -c release
bin=$(swift build --build-system native -c release --show-bin-path)
identity=$(bash script/local_identity.sh)
requirement="identifier \"app.colendar.mac\" and certificate leaf = H\"$identity\""

# Verify the replacement before stopping the GUI. Keep existing MCP clients alive.
mkdir -p dist
stage=$(mktemp -d "$PWD/dist/.build.XXXXXX")
trap 'rm -r "$stage"' EXIT
bundle="$stage/Colendar.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources/colendar"
cp "$bin/Colendar" "$bundle/Contents/MacOS/Colendar"
cp Integration/colendar/SKILL.md "$bundle/Contents/Resources/colendar/"
cp Info.plist "$bundle/Contents/"
cp -R ThirdParty/lunar-javascript "$bundle/Contents/Resources/"
bash script/bundle_fonts.sh "$bundle"
codesign --force --timestamp=none --sign "$identity" -r="designated => $requirement" "$bundle"
codesign --verify --strict -R="$requirement" "$bundle"

gui="^$app/Contents/MacOS/Colendar$"
if pkill -f "$gui"; then
    for ((attempt=0; attempt<50; attempt++)); do
        if ! pgrep -f "$gui" >/dev/null; then break; fi
        sleep 0.1
    done
fi
if pgrep -f "$gui" >/dev/null; then
    echo "The previous Colendar process is still running." >&2
    exit 1
fi
if [[ -d "$app" ]]; then
    mv "$app" "$stage/previous.app"
fi
if ! mv "$bundle" "$app"; then
    if [[ -d "$stage/previous.app" ]]; then
        trap - EXIT
        mv "$stage/previous.app" "$app"
    fi
    exit 1
fi
open -n "$app"
if [[ "${1:-}" == --verify ]]; then
    sleep 1
    pgrep -f "$gui" >/dev/null
fi
