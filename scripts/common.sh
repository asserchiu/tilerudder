#!/bin/bash
# Shared by the build, test, fixture, and CI entry points. Compatible with macOS Bash 3.2.
set -euo pipefail

project_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$project_dir"

fail() { printf 'error: %s\n' "$*" >&2; exit 1; }
[[ $(uname -s) == Darwin ]] || fail 'A macOS runner with Xcode or Command Line Tools is required.'

build_dir=${BUILD_DIR:-"$project_dir/.build"}
dist_dir=${DIST_DIR:-"$project_dir/dist"}
mkdir -p "$build_dir" "$dist_dir"
build_dir=$(cd "$build_dir" && pwd)
dist_dir=$(cd "$dist_dir" && pwd)
export BUILD_DIR="$build_dir" DIST_DIR="$dist_dir"

app_plist="$project_dir/Resources/Info.plist"
app_name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleName' "$app_plist")
app_executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app_plist")
app_identifier=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app_plist")
deployment_target() {
    /usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersionByArchitecture:$1" "$app_plist" 2>/dev/null ||
        /usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$app_plist"
}
# Prevent bundle metadata from escaping the chosen output directory.
[[ "$app_name" != */* && "$app_name" != .* && -n "$app_name" ]] || fail 'Invalid app name.'
[[ "$app_executable" != */* && "$app_executable" != .* && -n "$app_executable" ]] || fail 'Invalid executable name.'
app_dir="$dist_dir/$app_name.app"

host_arch=$(uname -m)
target_arch=${TARGET_ARCH:-$host_arch}
case "$target_arch" in arm64|x86_64) ;; *) fail 'TARGET_ARCH must be arm64 or x86_64.' ;; esac
minimum_macos=$(deployment_target "$target_arch")
host_minimum_macos=$(deployment_target "$host_arch")
configuration=${CONFIGURATION:-Release}
case "$configuration" in
    Release) optimization_flags=(-O) ;;
    Debug) optimization_flags=(-Onone -g) ;;
    *) fail 'CONFIGURATION must be Debug or Release.' ;;
esac
swift_language_version=5
sdk_path=$(xcrun --sdk macosx --show-sdk-path)
swift_compiler=$(xcrun --find swiftc)
export CLANG_MODULE_CACHE_PATH="$build_dir/clang-cache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"
compiler_flags=(-swift-version "$swift_language_version" -sdk "$sdk_path"
    -module-cache-path "$CLANG_MODULE_CACHE_PATH" -warnings-as-errors -Xlinker -fatal_warnings)

# Stamp only this checkout's revision; source exports may sit inside another repo.
# Optional paths extend the app/build inputs for dedicated tools such as screenshots.
build_source_revision() {
    local revision=unknown
    if [[ $(git -C "$project_dir" rev-parse --show-toplevel 2>/dev/null || true) == "$project_dir" ]]; then
        revision=$(git -C "$project_dir" rev-parse --verify HEAD)
        if [[ -n $(git -C "$project_dir" status --porcelain --untracked-files=normal -- Sources Resources scripts "$@") ]]; then
            revision="$revision-dirty"
        fi
    fi
    printf '%s\n' "$revision"
}
