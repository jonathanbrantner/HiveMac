#!/bin/bash
# Builds the app and zips it for a GitHub Release, with its SHA-256 file. Prints the gh command; does not publish.
# The version comes from the VERSION file in the repo root (bump it first).
set -euo pipefail
cd "$(dirname "$0")/.."
# Public downloads are signed ad hoc, never with a personal certificate.
HIVEMAC_SIGN_IDENTITY=- ./scripts/make-app.sh
V="$(tr -d '[:space:]' < ../VERSION)"
ZIP="build/HiveMac-${V}-macOS.zip"
rm -f "$ZIP" "$ZIP.sha256"
# ditto keeps the bundle structure and signature intact, unlike plain zip.
ditto -c -k --keepParent build/HiveMac.app "$ZIP"
# The built-in updater only installs a release that comes with a SHA-256 for its zip.
( cd build && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256" )
echo "Built swift/$ZIP and swift/$ZIP.sha256"
echo "Publish with (upload BOTH files, the updater needs the checksum): gh release create v${V} swift/${ZIP} swift/${ZIP}.sha256 --prerelease --title \"HiveMac ${V} (beta)\" --notes-file <notes file>"
