# bubblewrap static builds

GitHub Actions builds the upstream [bubblewrap 0.13.1](https://github.com/containers/bubblewrap/releases/tag/v0.13.1)
source for Linux x86-64 and ARM64 with musl and a static libcap. The workflow
uploads archives and SHA-256 manifests for verification and publishes them on
`v*` tags.

The build uses the pinned upstream source tarball in `sources/`, Meson, and
Alpine 3.24 `libcap-static`. SELinux support is disabled. Each archive includes
`bwrap`, licenses, `build-packages.txt`, and version/build notes.

bubblewrap requires unprivileged user namespaces in the kernel. Upstream removed
setuid support in v0.12.0; this build does not use setuid or file capabilities.
If user namespaces are disabled on the host, prefer a distribution package or
enable user namespaces as appropriate.

GitHub Releases carry the binary archives, `SHA256SUMS`, and the original upstream
source tarball.

## Build locally

Inside an Alpine 3.24 container:

```sh
sh build.sh x86_64
```

The build verifies `sources/SHA256SUMS`, checks that the result has no dynamic
interpreter or `NEEDED` entries, runs a sandbox smoke test when user namespaces
are available, and packages the result into `dist/`.
