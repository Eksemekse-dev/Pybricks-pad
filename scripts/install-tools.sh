#!/bin/sh
# Installs what is needed to build the IPA files. macOS only.
set -eu

if [ "$(uname)" != "Darwin" ]; then
    echo "IPA da się zbudować tylko na macOS (potrzebny jest Xcode)." >&2
    exit 1
fi

if ! xcodebuild -version >/dev/null 2>&1; then
    echo "Zainstaluj Xcode z App Store, otwórz go raz, a potem uruchom:" >&2
    echo "  sudo xcode-select -s /Applications/Xcode.app" >&2
    exit 1
fi

if ! command -v brew >/dev/null 2>&1; then
    echo "Brakuje Homebrew. Zainstaluj go według https://brew.sh i uruchom skrypt ponownie." >&2
    exit 1
fi

command -v xcodegen >/dev/null 2>&1 || brew install xcodegen
echo "Narzędzia gotowe."
