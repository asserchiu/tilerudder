#!/bin/bash
# Called only after both architecture jobs succeed. Reuses their exact ZIPs.
set -euo pipefail
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }
[[ $# == 2 ]] || fail 'Usage: publish-release.sh vX.Y.Z downloaded-artifact-directory'
tag=$1
[[ "$tag" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || fail 'Expected a stable vX.Y.Z tag.'
artifact_dir=$(cd "$2" && pwd)
assets=()
for arch in arm64 x86_64; do
    directory="$artifact_dir/package-$arch"
    archive="TileRudder-$arch.zip"
    [[ -f "$directory/$archive" && -f "$directory/$archive.sha256" ]] || fail "Missing package for $arch."
    (cd "$directory" && shasum -a 256 -c "$archive.sha256")
    assets+=("$directory/$archive" "$directory/$archive.sha256")
done
notes='Choose arm64 for Apple Silicon or x86_64 for Intel. See the README for supported macOS versions, setup, and Accessibility permission instructions.

These builds are ad-hoc signed and are not notarized.

Download the ZIP for your architecture and its .sha256 file. Verify with shasum -a 256 -c <filename>.sha256 before extracting.'
# --verify-tag prevents accidental tag creation. Existing releases are never
# overwritten; a failed upload may leave a draft to inspect before retrying.
gh release create "$tag" "${assets[@]}" --verify-tag --title "TileRudder $tag" \
    --generate-notes --notes "$notes"
