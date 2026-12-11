#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
xcodegen generate --quiet
xcodebuild -project LeoLumpen.xcodeproj -scheme LeoLumpen -configuration Release \
    -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$PWD/build" -quiet build
app="$PWD/build/Build/Products/Release/LeoLumpen.app"
codesign --verify --all-architectures --strict "$app"
archive="$PWD/build/LeoLumpen.zip"
ditto -c -k --norsrc --noextattr --keepParent "$app" "$archive"
printf 'Built %s\nPackaged %s\n' "$app" "$archive"
