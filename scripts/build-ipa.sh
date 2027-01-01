#!/bin/sh
# Builds ios/PybricksPad.ipa and ios/PybricksCam.ipa (unsigned).
set -eu
cd "$(dirname "$0")/.."
sh scripts/install-tools.sh
cd ios
../.tools/xcodegen/bin/xcodegen generate
for app in PybricksPad PybricksCam; do
    xcodebuild -project PybricksPad.xcodeproj -scheme "$app" -configuration Release \
        -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
        CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
    rm -rf Payload
    mkdir Payload
    cp -R "build/Build/Products/Release-iphoneos/$app.app" Payload/
    rm -f "$app.ipa"
    zip -qr "$app.ipa" Payload
done
rm -rf Payload
echo "Gotowe: ios/PybricksPad.ipa i ios/PybricksCam.ipa"
