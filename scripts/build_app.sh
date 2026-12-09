#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="TabsToTouchBar"
BUILD_DIR="$ROOT_DIR/build"
OBJ_DIR="$BUILD_DIR/obj"
MODULE_CACHE="$BUILD_DIR/ModuleCache"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
SDK_PATH="$(xcrun --show-sdk-path)"
TARGET="x86_64-apple-macosx13.0"
JOBS="$(sysctl -n hw.ncpu 2>/dev/null || echo 4)"

mkdir -p "$OBJ_DIR" "$MODULE_CACHE" "$MACOS_DIR" "$RESOURCES_DIR"

# 1. Compile CDFRBridge only if missing or source changed
BRIDGE_M="$ROOT_DIR/Sources/CDFRBridge/CDFRBridge.m"
BRIDGE_H="$ROOT_DIR/Sources/CDFRBridge/include/CDFRBridge.h"
BRIDGE_O="$OBJ_DIR/CDFRBridge.o"
if [[ ! -f "$BRIDGE_O" || "$BRIDGE_M" -nt "$BRIDGE_O" || "$BRIDGE_H" -nt "$BRIDGE_O" ]]; then
    clang -c "$BRIDGE_M" \
        -o "$BRIDGE_O" \
        -isysroot "$SDK_PATH" \
        -target "$TARGET" \
        -fobjc-arc \
        -fmodules \
        -fmodules-cache-path="$MODULE_CACHE" \
        -I"$ROOT_DIR/Sources/CDFRBridge/include" \
        -O2
fi

# 2. Compile TabsToTouchBarCore only if missing or any core source changed
CORE_O="$OBJ_DIR/TabsToTouchBarCore.o"
CORE_NEEDS_BUILD=0
if [[ ! -f "$CORE_O" || ! -f "$OBJ_DIR/TabsToTouchBarCore.swiftmodule" ]]; then
    CORE_NEEDS_BUILD=1
else
    for f in "$ROOT_DIR"/Sources/TabsToTouchBarCore/*.swift; do
        if [[ "$f" -nt "$CORE_O" ]]; then
            CORE_NEEDS_BUILD=1
            break
        fi
    done
fi

if [[ "$CORE_NEEDS_BUILD" -eq 1 ]]; then
    swiftc \
        -O \
        -j "$JOBS" \
        -whole-module-optimization \
        -sdk "$SDK_PATH" \
        -target "$TARGET" \
        -module-cache-path "$MODULE_CACHE" \
        -module-name TabsToTouchBarCore \
        -emit-module \
        -emit-module-path "$OBJ_DIR/TabsToTouchBarCore.swiftmodule" \
        -emit-object \
        -parse-as-library \
        "$ROOT_DIR"/Sources/TabsToTouchBarCore/*.swift \
        -o "$CORE_O"
fi

# 3. Compile TabsToTouchBar executable only if missing or inputs changed
BIN_OUT="$MACOS_DIR/$APP_NAME"
APP_NEEDS_BUILD=0
if [[ ! -f "$BIN_OUT" || "$BRIDGE_O" -nt "$BIN_OUT" || "$CORE_O" -nt "$BIN_OUT" || "$ROOT_DIR/Resources/Info.plist" -nt "$CONTENTS_DIR/Info.plist" ]]; then
    APP_NEEDS_BUILD=1
else
    for f in "$ROOT_DIR"/Sources/TabsToTouchBar/*.swift; do
        if [[ "$f" -nt "$BIN_OUT" ]]; then
            APP_NEEDS_BUILD=1
            break
        fi
    done
fi

if [[ "$APP_NEEDS_BUILD" -eq 1 ]]; then
    swiftc \
        -O \
        -j "$JOBS" \
        -sdk "$SDK_PATH" \
        -target "$TARGET" \
        -module-cache-path "$MODULE_CACHE" \
        -I "$OBJ_DIR" \
        -I "$ROOT_DIR/Sources/CDFRBridge/include" \
        -F "$SDK_PATH/System/Library/PrivateFrameworks" \
        -framework AppKit \
        -framework OSAKit \
        -framework ServiceManagement \
        -framework QuartzCore \
        -framework DFRFoundation \
        "$BRIDGE_O" \
        "$CORE_O" \
        "$ROOT_DIR"/Sources/TabsToTouchBar/*.swift \
        -o "$BIN_OUT"

    cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

    # Ad-hoc sign so macOS TCC remembers Automation permissions across launches
    codesign --force --deep --sign - "$APP_BUNDLE"
    echo "Built and signed: $APP_BUNDLE"
else
    echo "Up to date: $APP_BUNDLE"
fi
