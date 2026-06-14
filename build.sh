#!/usr/bin/env bash
#
# Build the two Debian packages from vendored sources:
#   nxp-pn5xx-dkms_<ver>-1_all.deb     (kernel driver, DKMS source package)
#   nfc-nci-pcsc_<ver>-1_amd64.deb     (libnfc-nci + ifdnfc-nci PC/SC handler)
#
# Pure userspace build: does NOT install anything system-wide. Output -> dist/.
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
VER="$(cat "$ROOT/VERSION")"
BUILD="$ROOT/build"
DIST="$ROOT/dist"
rm -rf "$BUILD" "$DIST"
mkdir -p "$BUILD" "$DIST"

echo "==> thinkpad-nfc-pcsc build, version $VER"

# ---------------------------------------------------------------------------
# 1. libnfc-nci  (autotools) -> staged into the userspace package tree
# ---------------------------------------------------------------------------
echo "==> [1/4] building libnfc-nci"
LNFC="$BUILD/linux_libnfc-nci"
cp -a "$ROOT/src/linux_libnfc-nci" "$LNFC"
USTAGE="$BUILD/nfc-nci-pcsc"            # data tree for the userspace .deb
mkdir -p "$USTAGE"
(
  cd "$LNFC"
  ./bootstrap
  ./configure --prefix=/usr --sysconfdir=/etc
  make -j"$(nproc)"
  make install DESTDIR="$USTAGE"        # -> $USTAGE/usr, $USTAGE/etc  (CONFIG_PATH=/etc)
)

# ---------------------------------------------------------------------------
# 2. ifdnfc-nci  (cmake) built against the *staged* libnfc-nci, no rpath
#    Trick: rewrite the staged .pc prefix to point into the stage, so
#    pkg-config resolves libnfc-nci from the stage while system libpcsclite
#    stays untouched (avoids PKG_CONFIG_SYSROOT_DIR clobbering system .pc).
# ---------------------------------------------------------------------------
echo "==> [2/4] building ifdnfc-nci"
PCDIR="$BUILD/pc"; mkdir -p "$PCDIR"
sed "s|^prefix=/usr|prefix=$USTAGE/usr|" \
    "$USTAGE/usr/lib/pkgconfig/libnfc-nci.pc" > "$PCDIR/libnfc-nci.pc"
IFD="$BUILD/ifdnfc-nci"
cp -a "$ROOT/src/ifdnfc-nci" "$IFD"
(
  cd "$IFD"
  mkdir -p build && cd build
  PKG_CONFIG_PATH="$PCDIR" cmake -DCMAKE_SKIP_RPATH=ON .. >/dev/null
  make
)

# ---------------------------------------------------------------------------
# 3. assemble nfc-nci-pcsc data tree + DEBIAN, then build the .deb
# ---------------------------------------------------------------------------
echo "==> [3/4] packaging nfc-nci-pcsc"
# handler
install -D -m0644 "$IFD/build/src/libifdnfc-nci.so" \
  "$USTAGE/usr/lib/pcsc/drivers/serial/libifdnfc-nci.so"
# static files (reader.conf.d, systemd units)
cp -a "$ROOT/packaging/nfc-nci-pcsc/files/." "$USTAGE/"
# prune dev cruft (runtime needs only the versioned .so + SONAME symlink)
rm -f  "$USTAGE/usr/lib/libnfc_nci_linux.la" "$USTAGE/usr/lib/libnfc_nci_linux.so"
rm -rf "$USTAGE/usr/include" "$USTAGE/usr/lib/pkgconfig"
# DEBIAN control dir (version-substituted)
mkdir -p "$USTAGE/DEBIAN"
for f in control conffiles postinst prerm postrm; do
  sed "s/@VER@/$VER/g" "$ROOT/packaging/nfc-nci-pcsc/DEBIAN/$f" > "$USTAGE/DEBIAN/$f"
done
chmod 0755 "$USTAGE/DEBIAN/postinst" "$USTAGE/DEBIAN/prerm" "$USTAGE/DEBIAN/postrm"
# accurate Installed-Size
SZ=$(du -sk "$USTAGE" --exclude=DEBIAN | cut -f1)
sed -i "s/^Installed-Size:.*/Installed-Size: $SZ/" "$USTAGE/DEBIAN/control" 2>/dev/null || \
  echo "Installed-Size: $SZ" >> "$USTAGE/DEBIAN/control"
fakeroot dpkg-deb --build "$USTAGE" "$DIST/nfc-nci-pcsc_${VER}-1_amd64.deb"

# ---------------------------------------------------------------------------
# 4. assemble nxp-pn5xx-dkms (source package) and build the .deb
# ---------------------------------------------------------------------------
echo "==> [4/4] packaging nxp-pn5xx-dkms"
KSTAGE="$BUILD/nxp-pn5xx-dkms"
SRCDIR="$KSTAGE/usr/src/nxp-pn5xx-$VER"
mkdir -p "$SRCDIR" "$KSTAGE/usr/share/nxp-pn5xx" "$KSTAGE/DEBIAN"
install -m0644 "$ROOT/src/nxp-pn5xx/pn5xx_i2c.c" "$ROOT/src/nxp-pn5xx/pn5xx_i2c.h" "$SRCDIR/"
install -m0644 "$ROOT/packaging/nxp-pn5xx-dkms/Makefile" "$SRCDIR/"
sed "s/@VER@/$VER/g" "$ROOT/packaging/nxp-pn5xx-dkms/dkms.conf" > "$SRCDIR/dkms.conf"
install -m0644 "$ROOT/packaging/nxp-pn5xx-dkms/blacklist-mainline.conf" "$KSTAGE/usr/share/nxp-pn5xx/"
for f in control postinst prerm postrm; do
  sed "s/@VER@/$VER/g" "$ROOT/packaging/nxp-pn5xx-dkms/DEBIAN/$f" > "$KSTAGE/DEBIAN/$f"
done
chmod 0755 "$KSTAGE/DEBIAN/postinst" "$KSTAGE/DEBIAN/prerm" "$KSTAGE/DEBIAN/postrm"
fakeroot dpkg-deb --build "$KSTAGE" "$DIST/nxp-pn5xx-dkms_${VER}-1_all.deb"

echo "==> done:"
ls -l "$DIST"/*.deb
