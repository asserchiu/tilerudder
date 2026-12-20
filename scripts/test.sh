#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
test_arch=${TEST_ARCH:-$host_arch}
case "$test_arch" in arm64|x86_64) ;; *) fail 'TEST_ARCH must be arm64 or x86_64.' ;; esac
test_minimum_macos=$(deployment_target "$test_arch")
test_dir="$build_dir/tests/$test_arch"
mkdir -p "$test_dir"
printf 'Test architecture: %s (host: %s), minimum macOS: %s\n' "$test_arch" "$host_arch" "$test_minimum_macos"
# Set TEST_ARCH=x86_64 to exercise Intel code under an already installed Rosetta.
# On an Intel runner this executes natively; unavailable architectures fail explicitly.
# Keep checks unoptimized so preconditions cannot be stripped by release flags.
"$swift_compiler" "${compiler_flags[@]}" -Onone \
    -target "$test_arch-apple-macos$test_minimum_macos" \
    Sources/TileRudder/Layout.swift Sources/TileRudder/Settings.swift Tests/main.swift \
    -o "$test_dir/LayoutChecks"
# Plain swiftc has no XCTest discovery, so keep the hand-written registry honest.
# PASS proves execution, but a mislabeled closure could still print the right name.
"$test_dir/LayoutChecks" | tee "$test_dir/logic.log"
awk '
    /^[[:space:]]*func test[A-Za-z0-9_]*\(/ {
        name = $0
        sub(/^[[:space:]]*func /, "", name)
        sub(/\(.*/, "", name)
        declared[name]++
    }
    /^[[:space:]]*\("test[A-Za-z0-9_]*",[[:space:]]*tests\.test[A-Za-z0-9_]*/ {
        split($0, quoted, "\"")
        name = substr($0, index($0, "tests.") + length("tests."))
        sub(/[),].*/, "", name)
        if (quoted[2] != name) {
            printf "error: registered test name %s does not match closure %s\n", quoted[2], name > "/dev/stderr"
            failed = 1
        }
    }
    /^PASS / {
        ran[$2]++
    }
    END {
        for (name in declared) {
            if (declared[name] != 1 || ran[name] != 1) {
                printf "error: %s is declared %d time(s) and ran %d time(s)\n", name,
                       declared[name], ran[name] > "/dev/stderr"
                failed = 1
            }
        }
        for (name in ran) {
            if (!(name in declared)) {
                printf "error: executed test %s is not declared\n", name > "/dev/stderr"
                failed = 1
            }
        }
        exit failed
    }
' Tests/main.swift "$test_dir/logic.log" || fail 'Logic test registry is incomplete or inconsistent.'
# Exercise the AppKit picker in a hidden window using local events, never global input.
"$swift_compiler" "${compiler_flags[@]}" -Onone \
    -target "$test_arch-apple-macos$test_minimum_macos" \
    Sources/TileRudder/Layout.swift Sources/TileRudder/InterfaceStyle.swift \
    Sources/TileRudder/HoverButton.swift Sources/TileRudder/GridPicker.swift Tests/GridPicker/main.swift \
    -o "$test_dir/GridPickerChecks"
"$test_dir/GridPickerChecks"
