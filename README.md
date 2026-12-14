# Orygami builds

Orygami is a teaching whiteboard. This repository only builds it: the
workflow `.github/workflows/build.yml` checks out the private source,
`voxell-tech/orygami`, builds it for macOS, Windows and Linux, and
publishes the result as releases here, which installed copies update
from. It holds no source code. Pull requests never start a build.

## Channels

An installed Orygami follows one of three channels, and reads the
manifest (`latest.json`, signed by `latest.json.sig`) of its own
channel and of every steadier one:

| Channel | Published from | Its manifest |
|---|---|---|
| Stable | a tag with a version alone, as `v0.2.0` | GitHub's latest release |
| Beta | a beta tag, as `v0.2.0-beta.1` | the release `beta` |
| Nightly | `main`'s newest commit, daily | the release `nightly` |

- A stable tag publishes a release, which becomes GitHub's latest
  unless a newer stable release exists.
- A beta tag publishes a pre-release. Its manifest is on that release
  and on the rolling release `beta`.
- A tag with any other suffix, as `v0.2.0-dev.1`, publishes a
  pre-release that no channel offers.
- A nightly's version is the source's `Cargo.toml` version with
  `-nightly.`, the day in UTC and the run's number, as
  `0.1.0-nightly.20261214.42`. Its files replace the last nightly's on
  the rolling release `nightly`, whose notes are the source commit's
  hash.
  No nightly is published when `main` has not changed since the last
  one, or when `Cargo.toml`'s version is already released as a stable
  tag here: raise it in the source after each stable release.
  Nightlies are not gated on the source's CI.

A tag must be the version in the source's `Cargo.toml`, or a semver
pre-release of it.

Each release holds:

- `Orygami-<version>-macos.zip`, the app for Apple-silicon Macs, which
  an update installs, and `Orygami-<version>-macos.dmg`.
- `Orygami-<version>-Setup.exe`, the Windows installer, which an update
  runs, and `Orygami-<version>-windows.zip`.
- `Orygami-<version>-linux-x64.tar.gz`: the `orygami` program, its
  `assets/` and `kit/` folders, and the licenses.

## Starting a build

- A version tag pushed to the source requests a build here, through
  the `repository_dispatch` event `build`.
- A scheduled run publishes a nightly every day.
- A run by hand, from the Actions tab or with `gh`:

```sh
# Publish a beta, or any version tag.
gh workflow run build.yml -R voxell-tech/orygami-builds -f ref=v0.1.0-beta.1
# Publish main's newest commit as a nightly now.
gh workflow run build.yml -R voxell-tech/orygami-builds -f nightly=true
# A test build of a branch or commit, kept only as the run's artifacts.
gh workflow run build.yml -R voxell-tech/orygami-builds -f ref=main
```

## Secrets and variables

- Secret `ORYGAMI_READ_TOKEN`: a fine-grained token with read access to
  the contents of `voxell-tech/orygami`.
- Secret `ORYGAMI_UPDATE_SIGNING_KEY`: the Ed25519 private key, in PEM,
  that signs each manifest. Without it a release offers no update.
- Variable `ORYGAMI_UPDATE_KEY`: its public half, in base64, built into
  each published build. Without it a build never looks for updates.

The key pair is made once:

```sh
openssl genpkey -algorithm ed25519 -out orygami-update.pem
openssl pkey -in orygami-update.pem -pubout -outform DER | tail -c 32 | base64
```

Whoever holds the private key can offer every installed Orygami a
program to run, so it is kept out of every repository.
