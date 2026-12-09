#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
OBJ_DIR="$BUILD_DIR/obj"
MODULE_CACHE="$BUILD_DIR/ModuleCache"
SDK_PATH="$(xcrun --show-sdk-path)"
TARGET="x86_64-apple-macosx13.0"

mkdir -p "$OBJ_DIR" "$MODULE_CACHE"

# Ensure TabsToTouchBarCore is compiled
if [[ ! -f "$OBJ_DIR/TabsToTouchBarCore.o" ]]; then
    swiftc \
        -O \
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
        -o "$OBJ_DIR/TabsToTouchBarCore.o"
fi

# Generate a lightweight XCTest-compatible runner in build/obj so tests run even with CLT only
cat > "$OBJ_DIR/TestRunner.swift" << 'EOF'
import Foundation

class XCTestCase {}

func XCTAssertEqual<T: Equatable>(_ a: T, _ b: T, file: StaticString = #file, line: UInt = #line) {
    if a != b {
        fputs("FAIL \(file):\(line): \(a) != \(b)\n", stderr)
        exit(1)
    }
}

func XCTAssertTrue(_ cond: Bool, file: StaticString = #file, line: UInt = #line) {
    if !cond {
        fputs("FAIL \(file):\(line): expected true\n", stderr)
        exit(1)
    }
}

func XCTAssertFalse(_ cond: Bool, file: StaticString = #file, line: UInt = #line) {
    if cond {
        fputs("FAIL \(file):\(line): expected false\n", stderr)
        exit(1)
    }
}

@main
struct Runner {
    static func main() {
        let suite = TabsToTouchBarCoreTests()
        suite.testGroupingByHostStripsOnlyWWWAndSortsAlphabetically()
        print("PASS: testGroupingByHostStripsOnlyWWWAndSortsAlphabetically")
        suite.testStateMachineDefaultsToAllTabsAndNavigatesCleanly()
        print("PASS: testStateMachineDefaultsToAllTabsAndNavigatesCleanly")
        suite.testAdaptiveTabStripLayoutAndCloseButtonVisibility()
        print("PASS: testAdaptiveTabStripLayoutAndCloseButtonVisibility")
        print("All 3 tests passed.")
    }
}
EOF

# Strip `import XCTest` and `@testable` into a temp copy for standalone swiftc execution
sed -e 's/^import XCTest$//' -e 's/@testable import/import/' \
    "$ROOT_DIR/Tests/TabsToTouchBarCoreTests/TabsToTouchBarCoreTests.swift" \
    > "$OBJ_DIR/CoreTestsStripped.swift"

swiftc \
    -sdk "$SDK_PATH" \
    -target "$TARGET" \
    -module-cache-path "$MODULE_CACHE" \
    -I "$OBJ_DIR" \
    "$OBJ_DIR/TabsToTouchBarCore.o" \
    "$OBJ_DIR/CoreTestsStripped.swift" \
    "$OBJ_DIR/TestRunner.swift" \
    -o "$OBJ_DIR/TabsToTouchBarCoreTestsRunner"

"$OBJ_DIR/TabsToTouchBarCoreTestsRunner"
