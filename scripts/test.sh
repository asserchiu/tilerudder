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
"$test_dir/LayoutChecks"
# Exercise the AppKit picker off-screen using local events, never global input.
"$swift_compiler" "${compiler_flags[@]}" -Onone \
    -target "$test_arch-apple-macos$test_minimum_macos" \
    Sources/TileRudder/Layout.swift Sources/TileRudder/InterfaceStyle.swift \
    Sources/TileRudder/HoverButton.swift Sources/TileRudder/GridPicker.swift Tests/GridPicker/main.swift \
    -o "$test_dir/GridPickerChecks"
"$test_dir/GridPickerChecks"
