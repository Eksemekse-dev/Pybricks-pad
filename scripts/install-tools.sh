#!/bin/sh
# Gets what is needed to build the IPA files. macOS only, no Homebrew.
set -eu
cd "$(dirname "$0")/.."

if [ "$(uname)" != "Darwin" ]; then
    echo "IPA da się zbudować tylko na macOS (potrzebny jest Xcode)." >&2
    exit 1
fi

if ! xcodebuild -version >/dev/null 2>&1; then
    echo "Zainstaluj Xcode, otwórz go raz, a potem uruchom:" >&2
    echo "  sudo xcode-select -s /Applications/Xcode.app" >&2
    exit 1
fi

# This release still runs on old macOS (10.13+), also on Intel.
version=2.43.0
sha=a4847ed77d3341a4d24049bc4424a3babca4c94ff1dcaaee923eaca2b32c678f
if [ ! -x .tools/xcodegen/bin/xcodegen ]; then
    mkdir -p .tools
    curl -fL -o .tools/xcodegen.zip \
        "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip"
    echo "$sha  .tools/xcodegen.zip" | shasum -a 256 -c -
    unzip -oq .tools/xcodegen.zip -d .tools
    rm .tools/xcodegen.zip
fi
echo "Narzędzia gotowe."
