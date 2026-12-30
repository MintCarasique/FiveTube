#!/bin/bash
# ./build.sh        -> build/FiveTube.ipa and build/FiveTube.deb for iOS 5 (armv7)
# ./build.sh sim    -> build/sim/FiveTube.app for the iOS Simulator (to check the logic only)
set -euo pipefail
cd "$(dirname "$0")"
VERSION=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
TOOLCHAIN=$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain
FLAGS=(-fobjc-arc -Os -g0 -Wall -Wno-deprecated-declarations -Wno-objc-missing-super-calls -fno-modules)
# QuickJS is not ours: its warnings are left alone.
CFLAGS=(-O2 -g0 -w -D_GNU_SOURCE)

python3 toolchain/strings.py Sources Resources
texts() {
    for l in en ru; do
        mkdir -p "$APP/$l.lproj"
        plutil -convert binary1 -o "$APP/$l.lproj/Localizable.strings" "Resources/$l.lproj/Localizable.strings"
    done
}

if [ "${1:-}" = sim ]; then
    APP=build/sim/FiveTube.app
    rm -rf build/sim; mkdir -p "$APP" build/sim/obj
    for f in Vendor/quickjs/*.c; do
        clang -target arm64-apple-ios15.0-simulator -isysroot "$(xcrun --sdk iphonesimulator --show-sdk-path)" "${CFLAGS[@]}" -c "$f" -o "build/sim/obj/$(basename "$f" .c).o" &
    done
    wait
    clang -target arm64-apple-ios15.0-simulator -isysroot "$(xcrun --sdk iphonesimulator --show-sdk-path)" "${FLAGS[@]}" -IVendor/quickjs Sources/*.m Sources/*.c build/sim/obj/*.o \
        -framework UIKit -framework Foundation -framework CoreFoundation -framework CoreGraphics -framework QuartzCore -framework AVFoundation \
        -framework CoreMedia -framework MediaPlayer -framework Security -Xlinker -platform_version -Xlinker ios-simulator -Xlinker 15.0 -Xlinker 14.0 -o "$APP/FiveTube"
    cp Resources/*.png Resources/*.js Resources/certs/*.cer "$APP/"; cp Vendor/quickjs/LICENSE "$APP/LICENSE-QuickJS.txt"
    texts
    sed -e 's/iPhoneOS</iPhoneSimulator</' -e 's/<string>5.0</<string>15.0</' -e 's/<string>armv7</<string>arm64</' Resources/Info.plist > "$APP/Info.plist"
    codesign -f -s - "$APP"
    exit
fi

APP=build/Payload/FiveTube.app
rm -rf build/obj build/Payload build/stubs; mkdir -p build/obj build/stubs "$APP"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
# -Wunguarded-availability turns every call that iOS 5 does not have into an error.
JOBS=()
for f in Sources/*.m Sources/*.c; do
    clang -target armv7-apple-ios5.0 -isysroot "$SDK" "${FLAGS[@]}" -IVendor/quickjs -Wunguarded-availability -Werror -ferror-limit=0 -c "$f" -o "build/obj/$(basename "${f%.*}").o" &
    JOBS+=($!)
done
clang -target armv7-apple-ios5.0 -isysroot "$SDK" "${FLAGS[@]}" -Wunguarded-availability -Werror -c Updater/update.m -o build/stubs/update.o &
JOBS+=($!)
for f in Vendor/quickjs/*.c; do
    clang -target armv7-apple-ios5.0 -isysroot "$SDK" "${CFLAGS[@]}" -c "$f" -o "build/obj/$(basename "$f" .c).o" &
    JOBS+=($!)
done
for j in "${JOBS[@]}"; do wait "$j"; done
clang -target armv7-apple-ios5.0 -isysroot "$SDK" -c toolchain/start.s -o build/obj/start.o

# The current SDK has no armv7 libraries. Link against empty stand-ins and let dyld find the symbols on the device.
stub() {
    cat > "build/stubs/$1.tbd" <<TBD
--- !tapi-tbd
tbd-version: 4
targets: [ armv7-ios ]
install-name: '$2'
current-version: $4
compatibility-version: 1
exports:
  - targets: [ armv7-ios ]
    symbols: [ $3 ]
...
TBD
}
stub System /usr/lib/libSystem.B.dylib 'dyld_stub_binder, _exit' 161.1
stub objc /usr/lib/libobjc.A.dylib '_objc_msgSend' 228
LIBS=(build/stubs/System.tbd build/stubs/objc.tbd)
# The versions in iOS 5.1. UIKit reads its own from the app: with a smaller one it treats the app as made for
# the first iPhone, with sheets over the whole screen and narrow tables.
for f in Foundation:890.1 CoreFoundation:690.1 UIKit:1700 CoreGraphics:600 QuartzCore:1.7 AVFoundation:2 CoreMedia:1 MediaPlayer:1 Security:1; do
    v=${f#*:} f=${f%:*}
    stub $f /System/Library/Frameworks/$f.framework/$f "_FTStub_$f" $v
    LIBS+=("build/stubs/$f.tbd")
done
link() {        # result, objects and libraries
    ld -arch armv7 -platform_version ios 5.0 6.0 -e start -undefined dynamic_lookup -dead_strip -headerpad 0x200 \
        "${@:2}" "$TOOLCHAIN"/usr/lib/clang/*/lib/darwin/libclang_rt.ios.a -o "$1"
    python3 toolchain/thumb.py "$1"
    strip -x "$1"
}
link "$APP/FiveTube" build/obj/*.o "${LIBS[@]}"
# Only the .deb needs it, see Updater/update.m.
link build/update build/stubs/update.o build/obj/{start,FTRelease,FTNet}.o build/stubs/{System,objc,Foundation,CoreFoundation,Security}.tbd

cp Resources/*.png Resources/*.js Resources/certs/*.cer "$APP/"; cp Vendor/quickjs/LICENSE "$APP/LICENSE-QuickJS.txt"
texts
plutil -convert binary1 -o "$APP/Info.plist" Resources/Info.plist
printf 'APPL????' > "$APP/PkgInfo"
python3 toolchain/sign.py "$APP/FiveTube" app.fivetube toolchain/entitlements.plist "$APP/Info.plist"
rm -f build/FiveTube.ipa
(cd build && zip -qryX FiveTube.ipa Payload)
python3 toolchain/sign.py build/update app.fivetube.update toolchain/update.plist "$APP/Info.plist"
mv build/update "$APP/update"
python3 toolchain/deb.py "$APP" build/FiveTube.deb "$VERSION" Resources/deb
ls -la build/FiveTube.ipa build/FiveTube.deb
