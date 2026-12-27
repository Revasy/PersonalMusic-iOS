#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
node test.cjs
node background-test.cjs
tmp=$(mktemp -d)
app="$tmp/Payload/Dalga.app"
mkdir -p "$app"
sdk=$(xcrun --sdk iphoneos --show-sdk-path)
xcrun --sdk iphoneos swiftc -parse-as-library -swift-version 5 -O -sdk "$sdk" -target arm64-apple-ios17.0 Dalga.swift Audio.swift Shelf.swift -o "$app/Dalga"
cp Background.js Dalga.user.js Info.plist "$app/"
plutil -lint "$app/Info.plist"
file "$app/Dalga" | grep arm64
(cd "$tmp" && zip -qr Dalga.ipa Payload)
mv "$tmp/Dalga.ipa" ./Dalga.ipa
unzip -t Dalga.ipa
