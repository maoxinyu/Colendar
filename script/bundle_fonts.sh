#!/bin/bash
# Run from the repository root before signing the application.
set -euo pipefail
target="$1/Contents/Resources/Fonts"
mkdir -p "$target"
fonts=(MiSans-{Light,Regular,Medium,Semibold,Bold}.ttf)
for dir in "${MISANS_DIR:-}" /Library/Fonts "$HOME/Library/Fonts"; do
    [[ -d "$dir" ]] || continue
    if (cd "$dir" && shasum -a 256 -c --status -) < script/misans.sha256 2>/dev/null; then
        for file in "${fonts[@]}"; do cp -X "$dir/$file" "$target/"; done
        break
    fi
done
if [[ ! -f "$target/MiSans-Regular.ttf" ]]; then
    temp=$(mktemp -d)
    trap 'rm -rf "$temp"' EXIT
    curl --fail --location --retry 3 https://hyperos.mi.com/font-download/MiSans.zip -o "$temp/MiSans.zip"
    for file in "${fonts[@]}"; do
        unzip -p "$temp/MiSans.zip" "MiSans/ttf/$file" > "$target/$file"
    done
fi
(cd "$target" && shasum -a 256 -c -) < script/misans.sha256
