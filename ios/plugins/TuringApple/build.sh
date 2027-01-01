#!/bin/sh
# Build against matching, generated Godot release headers. Device arm64 only.
set -eu
cd "$(dirname "$0")"
: "${GODOT_SOURCE:?Set GODOT_SOURCE to an absolute path to the Godot 4.7.2 source tree}"
(cd "$GODOT_SOURCE" && scons platform=ios target=template_release arch=arm64 bin/obj/core/object/class_db.ios.template_release.arm64.o)
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
xcrun --sdk iphoneos clang++ -std=gnu++17 -fno-exceptions -fobjc-arc -fblocks \
  -arch arm64 -miphoneos-version-min=14.0 -fmodules -fcxx-modules -O2 \
  -DNDEBUG -DIOS_ENABLED -DAPPLE_EMBEDDED_ENABLED -DUNIX_ENABLED -DTHREADS_ENABLED \
  -I"$GODOT_SOURCE" -I"$GODOT_SOURCE/platform/ios" -c TuringApple.mm -o "$build/plugin.o"
xcrun --sdk iphoneos libtool -static "$build/plugin.o" -o TuringApple.a
cp TuringApple.gdip.in TuringApple.gdip
