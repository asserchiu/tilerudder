#!/bin/bash
# Edit the source version before tagging; release builds never rewrite it.
set -euo pipefail
project_dir=$(cd "$(dirname "$0")/.." && pwd)
plist="$project_dir/Resources/Info.plist"
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }
[[ $# == 2 ]] || fail 'Usage: release-version.sh check vX.Y.Z | bump patch|minor|major'
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")
build=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")
[[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || fail 'Version must be X.Y.Z without leading zeroes.'
[[ "$build" =~ ^[1-9][0-9]*$ ]] || fail 'Build must be a positive integer.'
case "$1" in
    check)
        [[ "$2" == "v$version" ]] || fail "Tag $2 must match plist version v$version (stable tags only)."
        printf 'Validated %s (build %s)\n' "$2" "$build"
        ;;
    bump)
        IFS=. read -r major minor patch <<< "$version"
        case "$2" in
            patch) patch=$((patch + 1)) ;;
            minor) minor=$((minor + 1)); patch=0 ;;
            major) major=$((major + 1)); minor=0; patch=0 ;;
            *) fail 'Choose patch, minor, or major.' ;;
        esac
        next="$major.$minor.$patch"
        # Stage both edits together, preserving the original if validation fails.
        staged=$(mktemp "$project_dir/Resources/version.XXXXXX")
        trap 'rm -f "$staged"' EXIT
        cp -p "$plist" "$staged"
        /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $next" "$staged"
        /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $((build + 1))" "$staged"
        plutil -lint "$staged" >/dev/null
        # The staged file keeps the original permissions and replaces both fields atomically.
        mv "$staged" "$plist"
        printf '%s → %s (build %s)\nCommit Resources/Info.plist, then tag v%s.\n' "$version" "$next" "$((build + 1))" "$next"
        ;;
    *) fail 'Choose check or bump.' ;;
esac
