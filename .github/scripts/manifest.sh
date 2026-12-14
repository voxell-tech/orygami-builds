#!/usr/bin/env bash
# Writes dist/latest.json, the manifest an installed Orygami reads to
# find an update (crates/orygami_update in the source), and signs it
# into dist/latest.json.sig. Runs after every file the manifest names
# is in dist/.
#
# Usage: manifest.sh <version> <repository> <release> <notes>
# `version` is semver without the leading v, as 0.1.0-beta.1, the one
# the files are named by. `release` is the GitHub release that holds
# the files: the version's tag, or `nightly`.
# ORYGAMI_UPDATE_SIGNING_KEY: the Ed25519 private key, in PEM, whose
# public half published builds carry as ORYGAMI_UPDATE_KEY.
#
# Linux only: it uses GNU stat and base64.
set -euo pipefail

version=$1
repository=$2
release=$3
notes=$4
base=https://github.com/$repository/releases/download/$release

# A file of the release: its URL, SHA-256 in lowercase hex and length
# in bytes.
asset() {
  [[ -f $1 ]] || { echo "$1 is missing" >&2; exit 1; }
  jq -n \
    --arg url "$base/$(basename "$1")" \
    --arg sha256 "$(sha256sum "$1" | cut -d' ' -f1)" \
    --argjson size "$(stat -c %s "$1")" \
    '{url: $url, sha256: $sha256, size: $size}'
}

# The files an update installs, by the platform key the app looks up:
# the zipped Orygami.app and the Windows installer. Linux has none, as
# the app does not install itself there.
macos=$(asset "dist/Orygami-$version-macos.zip")
windows=$(asset "dist/Orygami-$version-Setup.exe")
jq -n \
  --arg version "$version" \
  --arg notes "$notes" \
  --arg page "https://github.com/$repository/releases/tag/$release" \
  --argjson macos "$macos" \
  --argjson windows "$windows" \
  '{version: $version, notes: $notes, page: $page,
    assets: {"macos-arm64": $macos, "windows-x64": $windows}}' \
  > dist/latest.json

key=$(mktemp)
trap 'rm -f "$key"' EXIT
chmod 600 "$key"
printf '%s\n' "$ORYGAMI_UPDATE_SIGNING_KEY" > "$key"
openssl pkeyutl -sign -rawin -inkey "$key" -in dist/latest.json \
  | base64 -w0 > dist/latest.json.sig
