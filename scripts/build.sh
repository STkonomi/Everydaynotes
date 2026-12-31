#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=15.0
app="build/随心记.app"
mkdir -p build/cache
args=(-import-objc-header Sources/Markdown.h -lcmark-gfm -parse-as-library -module-cache-path "$PWD/build/cache" Sources/Paper.swift)
if [[ ${1:-} == test ]]; then
    xcrun swiftc -D TESTING "${args[@]}" Tests/Smoke.swift -o build/Smoke
    build/Smoke
    exit
fi
mkdir -p "$app/Contents/MacOS"
cp Resources/Info.plist "$app/Contents/Info.plist"
xcrun swiftc -O "${args[@]}" -o "$app/Contents/MacOS/Paper"
codesign --force -s - "$app"
codesign --verify --strict "$app"
echo "$app"
