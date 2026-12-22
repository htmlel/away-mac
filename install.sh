#!/bin/sh
# Builds /Applications/Away.app for Apple silicon and Intel Macs.
# The app itself turns the remote control login job on and off.
set -e
cd "$(dirname "$0")"
app=/Applications/Away.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp Away.icns "$app/Contents/Resources/"
tmp=$(mktemp -d)
for arch in arm64 x86_64; do
  swiftc -O -parse-as-library -target "$arch-apple-macos14.0" Away.swift -o "$tmp/$arch"
done
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$app/Contents/MacOS/Away"
rm -rf "$tmp"
codesign --force -s - "$app"
