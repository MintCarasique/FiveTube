#!/bin/bash
# ./build.sh       -> build/IPA Installer.app
# ./build.sh test  -> checks the transfer against a fake device (test.py)
set -euo pipefail
cd "$(dirname "$0")"
FLAGS=(-fobjc-arc -Os -Wall -Werror -mmacosx-version-min=11.0 -framework Foundation -lz)
if [ "${1:-}" = test ]; then
    mkdir -p build
    clang "${FLAGS[@]}" test.m Install.m -o build/test
    exec python3 test.py build/test
fi
APP="build/IPA Installer.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
clang "${FLAGS[@]}" -arch arm64 -arch x86_64 -framework AppKit main.m Device.m Install.m -o "$APP/Contents/MacOS/ipa-install"
cp Info.plist "$APP/Contents/"
codesign -f -s - "$APP"
