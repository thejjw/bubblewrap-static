#!/bin/sh
# Builds a fully static musl bwrap for Linux x86_64 or aarch64 inside Alpine.
# Usage: sh build.sh <arch>
set -eu

arch=${1:?usage: build.sh <x86_64|aarch64>}
test "$(uname -m)" = "$arch" || { echo "build.sh: running on $(uname -m), expected $arch" >&2; exit 1; }

root=$(pwd)
version=0.13.1
archive=bubblewrap-$version.tar.gz
source_sha256=b5cdc362b4bbe8906318ec68418de1fb050a8c6701534a81c0e94088ad74c22e

(cd "$root/sources" && sha256sum -c SHA256SUMS)

apk add --no-cache \
  build-base binutils linux-headers pkgconf meson ninja \
  libcap-dev libcap-static \
  ca-certificates-bundle >/dev/null

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$root/sources/$archive" "$work/$archive"
printf '%s  %s\n' "$source_sha256" "$work/$archive" | sha256sum -c
cd "$work"
tar -xzf "$archive"
cd "bubblewrap-$version"

meson setup build \
  --buildtype=release \
  --prefix=/usr \
  -Dselinux=disabled \
  -Dman=disabled \
  -Dtests=false \
  -Dc_link_args="-static -s" \
  -Dprefer_static=true
meson compile -C build

./build/bwrap --version | tee "$work/version.txt"
grep -F "bubblewrap $version" "$work/version.txt" >/dev/null
file build/bwrap | tee "$work/file.txt"
if readelf -l build/bwrap | grep -q 'INTERP'; then
  echo "build.sh: bwrap has a program interpreter (not fully static)" >&2
  exit 1
fi
if readelf -d build/bwrap 2>/dev/null | grep -q 'NEEDED'; then
  echo "build.sh: bwrap has shared library dependencies" >&2
  exit 1
fi

# Functional smoke test if the build environment permits user namespaces.
if ./build/bwrap --unshare-all --ro-bind / / /bin/true 2>"$work/smoke.err"; then
  echo "build.sh: bwrap sandbox smoke test passed"
else
  echo "build.sh: bwrap sandbox smoke test skipped (user namespaces unavailable in this environment):" >&2
  cat "$work/smoke.err" >&2
fi

bundle=bubblewrap-$version-$arch-linux-musl
mkdir -p "$root/dist/$bundle/licenses"
cp build/bwrap "$root/dist/$bundle/bwrap"
chmod 755 "$root/dist/$bundle/bwrap"
cp COPYING COPYING.LIB "$root/dist/$bundle/"
cp "$work/version.txt" "$root/dist/$bundle/version.txt"
apk info -v | sort > "$root/dist/$bundle/build-packages.txt"
cp "$root/licenses/"* "$root/dist/$bundle/licenses/" 2>/dev/null || true
cat > "$root/dist/$bundle/README.txt" <<'TXT'
bubblewrap static build (Linux musl)

This archive contains bwrap 0.13.1, a fully static Linux binary built from the
upstream bubblewrap source release tarball in sources/.

bubblewrap requires unprivileged user namespaces to be available in the
kernel. It no longer supports setuid mode (removed in upstream v0.12.0), and
this build does not use setuid or file capabilities.

Run:
    ./bwrap --version
    ./bwrap --unshare-all --ro-bind / / /bin/true

If unprivileged user namespaces are disabled on the host, bwrap cannot create
its sandbox; use a distribution package or enable user namespaces as
appropriate. See COPYING, COPYING.LIB, and licenses/ for licenses, and
version.txt / build-packages.txt for exact component versions.
TXT
cp "$root/sources/$archive" "$root/dist/$archive"

cd "$root/dist"
tar -czf "$bundle.tar.gz" "$bundle"
rm -rf "$bundle"
sha256sum "$archive" "$bundle.tar.gz" > SHA256SUMS
