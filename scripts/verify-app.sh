#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
verified_app=${1:-$app_dir}
plist="$verified_app/Contents/Info.plist"
executable="$verified_app/Contents/MacOS/$app_executable"
plutil -lint "$plist"

read_plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist"; }
normalized_version() { awk -F. '{printf "%d.%d.%d", $1, $2, $3}' <<< "$1"; }
[[ $(read_plist CFBundleIdentifier) == "$app_identifier" ]] || fail 'Bundle identifier mismatch.'
[[ $(read_plist CFBundleExecutable) == "$app_executable" ]] || fail 'Bundle executable mismatch.'
for version_key in CFBundleShortVersionString CFBundleVersion; do
    [[ $(read_plist "$version_key") == "$(/usr/libexec/PlistBuddy -c "Print :$version_key" "$app_plist")" ]] || fail 'Bundle version mismatch.'
done
[[ $(read_plist TileRudderSourceRevision) =~ ^([0-9a-f]{40}(-dirty)?|unknown)$ ]] || fail 'Invalid source revision.'
[[ $(xcrun lipo -archs "$executable") == "$target_arch" ]] || fail 'Executable architecture mismatch.'
# Verify both the loader's minimum version and Launch Services metadata.
# A plist-only change cannot make a binary compatible with an older OS.
binary_minimum=$(xcrun vtool -show-build "$executable" | awk '$1 == "minos" {print $2}')
expected_minimum=$(normalized_version "$minimum_macos")
[[ -n "$binary_minimum" && $(normalized_version "$binary_minimum") == "$expected_minimum" ]] || fail 'Mach-O deployment target mismatch.'
[[ $(normalized_version "$(read_plist LSMinimumSystemVersion)") == "$expected_minimum" ]] || fail 'Plist deployment target mismatch.'
[[ $(normalized_version "$(read_plist LSMinimumSystemVersionByArchitecture:x86_64)") == $(normalized_version "$(deployment_target x86_64)") ]] || fail 'Intel deployment policy mismatch.'
codesign --verify --strict "$verified_app"
printf 'Verified %s, minimum macOS %s: %s\n' "$target_arch" "$minimum_macos" "$verified_app"
