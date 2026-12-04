#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
fixture_dir="$build_dir/WindowFixture.app"
mkdir -p "$fixture_dir/Contents/MacOS"
"$swift_compiler" "${compiler_flags[@]}" -Onone \
    -target "$host_arch-apple-macos$host_minimum_macos" \
    Tests/WindowFixture.swift -o "$fixture_dir/Contents/MacOS/WindowFixture"
cp "$app_plist" "$fixture_dir/Contents/Info.plist"
plutil -replace CFBundleExecutable -string WindowFixture "$fixture_dir/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$app_identifier-fixture" "$fixture_dir/Contents/Info.plist"
plutil -replace CFBundleName -string "$app_name Test Window" "$fixture_dir/Contents/Info.plist"
plutil -replace CFBundleDisplayName -string "$app_name Test Window" "$fixture_dir/Contents/Info.plist"
plutil -replace LSMinimumSystemVersion -string "$host_minimum_macos" "$fixture_dir/Contents/Info.plist"
plutil -remove LSUIElement "$fixture_dir/Contents/Info.plist"
codesign --force --sign - "$fixture_dir"
codesign --verify --strict "$fixture_dir"
printf 'open "%s" --args "%s"\n' "$fixture_dir" "$build_dir/window-fixture.json"
