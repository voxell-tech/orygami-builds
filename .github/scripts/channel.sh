#!/usr/bin/env bash
# Keeps the rolling release of a channel other than stable, `beta` or
# `nightly`, where that channel's copies read their manifest. The first
# run creates it as a pre-release, which GitHub never makes the latest
# release; each later run moves its tag to `commit`.
#
# Usage: channel.sh <release> <commit> <title> <repository>
# `commit` is a commit of `repository`, this one, never of the source.
set -euo pipefail

release=$1
commit=$2
title=$3
repository=$4

if gh release view "$release" --repo "$repository" >/dev/null 2>&1; then
  gh api --method PATCH "repos/$repository/git/refs/tags/$release" \
    -f sha="$commit" -F force=true >/dev/null
else
  gh release create "$release" \
    --repo "$repository" \
    --target "$commit" \
    --title "$title" \
    --notes "" \
    --prerelease
fi
