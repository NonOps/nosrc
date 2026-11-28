# Release process

## Version convention

The public release identifier is a milestone, not a patch release:

- `v0.1` — first usable MVP.
- `v0.2` — next planned milestone.
- `v0.3` — following planned milestone.
- Continue with `vMAJOR.MINOR` for later milestones.

Use the exact same two-component value for the Git tag and GitHub Release name. Do not create tags or releases such as `v0.1.0`, `v0.1.1`, or prerelease variants.

Cargo requires a three-component SemVer package version. Keep that internal version in `Cargo.toml` (currently `0.1.0`); its major and minor components must match the public release tag. For example, Cargo package version `0.1.0` maps to public release `v0.1`, and package version `0.2.0` maps to `v0.2`. The release tag is deliberately not the literal Cargo package version.

## Creating a release

1. Complete the milestone and merge its implementation into `main`.
2. Update the Cargo package version's major/minor components for the milestone, retaining Cargo's three-component format.
3. Confirm CI is green on `main`.
4. Create and push the two-component tag:

   ```sh
   git tag v0.1
   git push origin v0.1
   ```

5. The Release workflow validates the tag against `Cargo.toml` and requires the tagged commit to be reachable from `main`.
6. It runs the Windows and macOS test suite (`platforms.yml`), builds Linux x86_64, Linux aarch64, macOS Apple Silicon, and Windows x86_64 (MSVC) release binaries, then smoke-tests the Linux x86_64 release binary by exporting and serving a bundle offline without provider credentials.
7. Only after every gate passes does it create the GitHub Release, upload the archives and `SHA256SUMS`, and publish the multi-architecture container image to `ghcr.io/nonops/nosrc`.

The workflow rejects tags with a patch component, prerelease suffix, major/minor mismatch, or a commit that is not already on `main`. If a required check fails, no release is published; fix the problem, delete the tag, and tag again. Linux binaries are built on Ubuntu 24.04 and require glibc 2.39 or later. These are glibc builds, not musl/static builds. Windows x86_64 binaries are built natively with the MSVC toolchain. The container uses Debian Trixie and runs as UID/GID 10001. Checksums are integrity checks only: artifacts are not described as signed or attested.

## Validation

CI runs the release-policy script's self-tests on every pull request and push to `main`:

```sh
bash scripts/check-release-tag.sh --self-test
```

To validate a prospective tag locally without creating it:

```sh
bash scripts/check-release-tag.sh v0.1
```
