#!/bin/bash
set -euo pipefail
# Isolate CI outputs from the locally installed/running development app.
project_dir=$(cd "$(dirname "$0")/.." && pwd)
ci_arch=${TARGET_ARCH:-$(uname -m)}
case "$ci_arch" in arm64|x86_64) ;; *) printf 'error: TARGET_ARCH must be arm64 or x86_64.\n' >&2; exit 1 ;; esac
export BUILD_DIR=${BUILD_DIR:-"$project_dir/.build/ci/$ci_arch"}
export DIST_DIR=${DIST_DIR:-"$BUILD_DIR/artifacts"}
source "$project_dir/scripts/common.sh"

for script in "$project_dir"/scripts/*.sh; do bash -n "$script"; done
{
    printf 'Configuration: %s\nArchitecture: %s\nMinimum macOS: %s\nSwift language: %s\n' \
        "$configuration" "$target_arch" "$minimum_macos" "$swift_language_version"
    "$swift_compiler" --version
    printf 'SDK version: %s\n' "$(xcrun --sdk macosx --show-sdk-version)"
    printf 'Developer directory: %s\n' "${DEVELOPER_DIR:-$(xcode-select -p)}"
} | tee "$dist_dir/toolchain.txt"
{
    python3 "$project_dir/Tests/release.py"
    bash "$project_dir/scripts/test.sh"
} 2>&1 | tee "$dist_dir/tests.log"
bash "$project_dir/scripts/build-app.sh" 2>&1 | tee "$dist_dir/build.log"
archive="$dist_dir/$app_name-$target_arch.zip"
# ditto preserves macOS bundle metadata; CI does not install or launch the app.
ditto -c -k --sequesterRsrc --keepParent "$app_dir" "$archive"
(cd "$dist_dir" && shasum -a 256 "$app_name-$target_arch.zip") > "$archive.sha256"
printf 'CI artifacts: %s\n' "$dist_dir"
