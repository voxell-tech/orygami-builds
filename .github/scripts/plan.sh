#!/usr/bin/env bash
# Decides what a run builds and where it publishes it, and writes the
# result to GITHUB_OUTPUT:
#
# - build: false when the run builds nothing.
# - ref: the commit, or for a test build the ref, of the source to
#   check out.
# - version: semver without the leading v, which the files are named
#   by and a published build carries as ORYGAMI_VERSION.
# - channel: stable, beta or nightly, which a published build carries
#   as ORYGAMI_CHANNEL; empty for a pre-release no channel offers and
#   for a test build.
# - release: the release of this repository the files are published
#   to; empty for a test build.
# - notes: the published release's notes, which name the source commit.
#
# Environment:
# - NIGHTLY: true for a nightly.
# - REF: the source ref a run by hand or a dispatch names; main when
#   empty.
# - SOURCE: the source repository; SOURCE_TOKEN reads it.
# - GITHUB_REPOSITORY: this repository; GH_TOKEN reads it.
set -euo pipefail

output() {
  printf '%s\n' "$@" >> "$GITHUB_OUTPUT"
}

skip() {
  echo "$1"
  output build=false
  exit 0
}

# The source's REST API, read with the source's token.
source_api() {
  GH_TOKEN=$SOURCE_TOKEN gh api "repos/$SOURCE/$1" "${@:2}"
}

# The version in the source's root Cargo.toml at a commit: the first
# `version = "..."` line, the workspace's.
cargo_version() {
  source_api "contents/Cargo.toml?ref=$1" -H 'Accept: application/vnd.github.raw' |
    sed -n '/^version = "/{s/^version = "\([^"]*\)".*/\1/p;q;}'
}

# The source commit the last nightly was built from, which its notes
# name; empty before the first nightly.
last_nightly() {
  local body err
  err=$(mktemp)
  if body=$(gh release view nightly --repo "$GITHUB_REPOSITORY" \
    --json body --jq .body 2>"$err"); then
    grep -o "$SOURCE@[0-9a-f]\{40\}" <<<"$body" | head -n 1 | cut -d@ -f2 || true
  elif ! grep -q 'release not found' "$err"; then
    cat "$err" >&2
    exit 1
  fi
}

# Whether this repository already has the stable tag v<version>.
released() {
  local status=0
  git ls-remote --exit-code --tags \
    "https://github.com/$GITHUB_REPOSITORY.git" "refs/tags/v$1" >/dev/null ||
    status=$?
  case $status in
    0) return 0 ;;
    2) return 1 ;;
    *) echo "::error::Reading the tags of $GITHUB_REPOSITORY failed."; exit 1 ;;
  esac
}

ref=${REF:-main}
ref=${ref#refs/tags/}
ref=${ref#refs/heads/}
if ! [[ $ref =~ ^[A-Za-z0-9._/-]+$ ]]; then
  echo "::error::The ref has characters that are not allowed."
  exit 1
fi

channel=
release=
if [ "$NIGHTLY" = true ]; then
  if [ "$ref" != main ]; then
    echo "::warning::A nightly builds main; the ref $ref is ignored."
  fi
  # No CI gate: the source's own Actions cannot run at present, so
  # main's newest commit is built whether or not its CI passed.
  ref=$(source_api commits/main --jq .sha)
  last=$(last_nightly)
  if [ "$ref" = "$last" ]; then
    skip "The nightly is already main's newest commit, $ref."
  fi
  cargo=$(cargo_version "$ref")
  [ -n "$cargo" ] || { echo "::error::Cargo.toml at $ref has no version."; exit 1; }
  # A nightly of a released version sorts below the release, so no
  # nightly copy would take it.
  if released "$cargo"; then
    echo "::warning::v$cargo is released: raise the version in the source's Cargo.toml for the next nightly."
    skip "No nightly of a released version."
  fi
  # The day in UTC and the run's number only grow, so semver orders
  # nightlies as they were published.
  version=$cargo-nightly.$(date -u +%Y%m%d).$GITHUB_RUN_NUMBER
  channel=nightly
  release=nightly
elif [[ $ref == v[0-9]* ]]; then
  release=$ref
  version=${ref#v}
  ref=$(source_api "commits/$release" --jq .sha)
  cargo=$(cargo_version "$ref")
  # A tag publishes the version Cargo.toml names, or a pre-release of it.
  if [ "$version" != "$cargo" ] && [[ $version != "$cargo"-* ]]; then
    echo "::error::The tag $release is not v$cargo, the version in the source's Cargo.toml, or a pre-release of it."
    exit 1
  fi
  case $version in
    *-beta.*) channel=beta ;;
    *-*) ;;
    *) channel=stable ;;
  esac
else
  # A test build: the packaging scripts require a version, and this
  # one sorts below every release.
  version=0.0.0-test.$GITHUB_RUN_NUMBER
fi

# The app parses a published version as semver.
number='(0|[1-9][0-9]*)'
word='(0|[1-9][0-9]*|[0-9]*[a-zA-Z-][0-9a-zA-Z-]*)'
semver="^$number\.$number\.$number(-$word(\.$word)*)?(\+[0-9a-zA-Z-]+(\.[0-9a-zA-Z-]+)*)?$"
if ! [[ $version =~ $semver ]]; then
  echo "::error::$version is not a semver version."
  exit 1
fi

output \
  build=true \
  "ref=$ref" \
  "version=$version" \
  "channel=$channel" \
  "release=$release" \
  "notes=Orygami v$version, built from $SOURCE@$ref."
echo "Builds $version${release:+ for the release $release}${channel:+ on the $channel channel}."
