#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="TabsToTouchBar"
BUILD_DIR="$ROOT_DIR/build"
OBJ_DIR="$BUILD_DIR/obj"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
SDK_PATH="$(xcrun --show-sdk-path)"
TARGET="x86_64-apple-macosx13.0"

rm -rf "$OBJ_DIR" "$APP_BUNDLE"
mkdir -p "$OBJ_DIR/ModuleCache" "$MACOS_DIR" "$RESOURCES_DIR"

# 1. Compile CDFRBridge (Objective-C private DFR/NSTouchBar bridge)
clang -c "$ROOT_DIR/Sources/CDFRBridge/CDFRBridge.m" \
    -o "$OBJ_DIR/CDFRBridge.o" \
    -isysroot "$SDK_PATH" \
    -target "$TARGET" \
    -fobjc-arc \
    -fmodules \
    -fmodules-cache-path="$OBJ_DIR/ModuleCache" \
    -I"$ROOT_DIR/Sources/CDFRBridge/include" \
    -O2

# 2. Compile TabsToTouchBarCore module
swiftc \
    -O \
    -whole-module-optimization \
    -sdk "$SDK_PATH" \
    -target "$TARGET" \
    -module-cache-path "$OBJ_DIR/ModuleCache" \
    -module-name TabsToTouchBarCore \
    -emit-module \
    -emit-module-path "$OBJ_DIR/TabsToTouchBarCore.swiftmodule" \
    -emit-object \
    -parse-as-library \
    "$ROOT_DIR"/Sources/TabsToTouchBarCore/*.swift \
    -o "$OBJ_DIR/TabsToTouchBarCore.o"

# 3. Compile TabsToTouchBar executable linking CDFRBridge + TabsToTouchBarCore
swiftc \
    -O \
    -sdk "$SDK_PATH" \
    -target "$TARGET" \
    -module-cache-path "$OBJ_DIR/ModuleCache" \
    -I "$OBJ_DIR" \
    -I "$ROOT_DIR/Sources/CDFRBridge/include" \
    -F "$SDK_PATH/System/Library/PrivateFrameworks" \
    -framework AppKit \
    -framework OSAKit \
    -framework ServiceManagement \
    -framework QuartzCore \
    -framework DFRFoundation \
    "$OBJ_DIR/CDFRBridge.o" \
    "$OBJ_DIR/TabsToTouchBarCore.o" \
    "$ROOT_DIR"/Sources/TabsToTouchBar/*.swift \
    -o "$MACOS_DIR/$APP_NAME"

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

# Ad-hoc sign so macOS TCC remembers Automation permissions across launches
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Built and signed: $APP_BUNDLE"
