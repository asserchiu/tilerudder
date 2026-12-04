#!/bin/bash
# Compile a separate, isolated AppKit helper; never launch the user's installed app.
set -euo pipefail
source "$(dirname "$0")/common.sh"
[[ $# -le 1 ]] || fail 'Usage: screenshots.sh [output-directory]'
capture_dir="$build_dir/screenshots"
output=${1:-"$capture_dir/output"}
mkdir -p "$capture_dir" "$output"
output=$(cd "$output" && pwd)
helper="$capture_dir/TileRudderScreenshots.app"
mkdir -p "$helper/Contents/MacOS"
"$swift_compiler" "${compiler_flags[@]}" -Onone -D SCREENSHOTS \
    -target "$host_arch-apple-macos$host_minimum_macos" \
    Sources/TileRudder/*.swift Tools/Screenshots/Capture.swift \
    -o "$helper/Contents/MacOS/TileRudderScreenshots"
cp "$app_plist" "$helper/Contents/Info.plist"
plutil -replace CFBundleExecutable -string TileRudderScreenshots "$helper/Contents/Info.plist"
# A unique preference domain keeps captures independent of real settings and prior runs.
plutil -replace CFBundleIdentifier -string "com.asserchiu.tilerudder.screenshots.$(uuidgen)" "$helper/Contents/Info.plist"
revision=$(build_source_revision Tools/Screenshots)
plutil -replace TileRudderSourceRevision -string "$revision" "$helper/Contents/Info.plist"
"$helper/Contents/MacOS/TileRudderScreenshots" "$output"
printf 'Generated 7 originals and 4 presentation images in %s\n' "$output"
