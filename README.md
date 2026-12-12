# Orygami builds

Orygami is a teaching whiteboard. This repository only builds it:
GitHub Actions here build the release binaries for Linux, Windows and
macOS, and publish them as workflow artifacts and as releases.

It holds no source code. A build is started by hand from the Actions
tab ("Build", with the version to build), or by a version tag on the
Orygami repository. Pull requests never start a build.

Each release has one archive per system: the `orygami` program, its
`assets/` and `kit/` folders, and the licenses.
