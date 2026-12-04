#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

# Stamp the built bundle, never the source plist. An exported source tree may
# sit inside another repository, whose commit must not be mistaken for ours.
source_revision=unknown
if [[ $(git -C "$project_dir" rev-parse --show-toplevel 2>/dev/null || true) == "$project_dir" ]]; then
    source_revision=$(git -C "$project_dir" rev-parse --verify HEAD)
    # Only app/build inputs affect this label; local handoffs and docs do not.
    if [[ -n $(git -C "$project_dir" status --porcelain --untracked-files=normal -- Sources Resources scripts) ]]; then
        source_revision="$source_revision-dirty"
    fi
fi

stage_dir=$(mktemp -d "$build_dir/app.XXXXXX")
trap 'rm -rf "$stage_dir"' EXIT
stage_app="$stage_dir/$app_name.app"
mkdir -p "$stage_app/Contents/MacOS"
# Direct swiftc avoids the local SwiftPM manifest-library mismatch, with no dependencies.
"$swift_compiler" "${compiler_flags[@]}" "${optimization_flags[@]}" \
    -target "$target_arch-apple-macos$minimum_macos" \
    "$project_dir"/Sources/TileRudder/*.swift -o "$stage_app/Contents/MacOS/$app_executable"
cp "$app_plist" "$stage_app/Contents/Info.plist"
plutil -replace LSMinimumSystemVersion -string "$minimum_macos" "$stage_app/Contents/Info.plist"
plutil -replace TileRudderSourceRevision -string "$source_revision" "$stage_app/Contents/Info.plist"
codesign --force --sign "${SIGN_IDENTITY:--}" --identifier "$app_identifier" "$stage_app"
bash "$project_dir/scripts/verify-app.sh" "$stage_app"
# Publish only a complete, verified bundle; discard stale resources from earlier builds.
if [[ -e "$app_dir" ]]; then mv "$app_dir" "$stage_dir/previous.app"; fi
if ! mv "$stage_app" "$app_dir"; then
    if [[ -e "$stage_dir/previous.app" ]]; then mv "$stage_dir/previous.app" "$app_dir"; fi
    fail 'Could not publish the built app.'
fi
printf '%s\n' "$app_dir"
