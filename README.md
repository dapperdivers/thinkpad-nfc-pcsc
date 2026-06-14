# thinkpad-nfc-pcsc

Use the embedded **NXP NCI NFC controller** (`NXP1001` / NPC300) found in many
ThinkPads as a **PC/SC contactless smartcard reader** on Linux — so `opensc`,
PAM, GPG, browsers, etc. can do contactless APDU (PIV, OpenPGP, eID, payment
cards, transit cards…).

The mainline kernel NFC subsystem (`nfc`/`nci`/`nxp-nci`) drives this chip for
tags/NDEF only and **cannot feed PC/SC**, and that subsystem is effectively
orphaned upstream. This repo packages the proven out-of-tree stack instead, as
two clean Debian packages with DKMS, an ACPI safety guard, and CI.

## What you get

```
chip ──> pn5xx_i2c (DKMS) ──> /dev/pn544 ──> libnfc-nci ──> ifdnfc-nci ──> pcscd ──> opensc/PAM/GPG
```

| Package | Contents |
|---|---|
| `nxp-pn5xx-dkms` | out-of-tree kernel driver (DKMS, auto-rebuilds per kernel, MOK-signed). On install it **only** blacklists the mainline NFC modules if an `NXP1001` controller is actually present. |
| `nfc-nci-pcsc` | `libnfc-nci` + the `ifdnfc-nci` PC/SC IFD handler, reader definition, a pcscd seccomp drop-in (`sched_setscheduler`), and a suspend-resume re-init hook. |

## Supported hardware

NXP `NXP1001` / NPC300 NFC module — confirmed on **ThinkPad T480s**, reported on
T470 and X1 Carbon (mid-2018+). The DKMS package is **safe to install on any
machine**: if it doesn't find an `NXP1001` ACPI device it builds the module but
does **not** touch your existing NFC setup.

> Not all ThinkPads use this module — some route NFC through Broadcom
> ControlVault or Alcor chips, which this does not support.

## Install

Grab the two `.deb`s from the [latest release](../../releases/latest) and:

```sh
sudo apt install ./nxp-pn5xx-dkms_*_all.deb ./nfc-nci-pcsc_*_amd64.deb
```

Verify:

```sh
opensc-tool --list-readers      # should list:  NFC NCI 00 00
# tap a contactless card, then:
opensc-tool --atr               # prints the card ATR
```

## Build from source

No system pollution — produces both `.deb`s in `dist/`:

```sh
sudo apt install build-essential autoconf automake libtool pkg-config cmake libpcsclite-dev fakeroot
./build.sh
```

## Kernel compatibility

- The driver builds on kernels from 4.15 through **7.x** (verified) thanks to
  in-source version guards.
- **DKMS** (`AUTOINSTALL=yes`) rebuilds it automatically for every kernel you
  install — including kernel 7 and beyond.
- CI compiles the module against Debian stable/testing/**sid** (newest upstream
  kernel) and Ubuntu on every push, so a kernel that breaks the build is caught
  early. If a future kernel removes an API the driver uses (it relies on some
  deprecated legacy GPIO/OF calls), the fix is a small version-guarded patch to
  `src/nxp-pn5xx/pn5xx_i2c.c` plus a version bump.

## Uninstall

```sh
sudo apt remove nfc-nci-pcsc nxp-pn5xx-dkms
```
This removes the blacklist, rebuilds the initramfs, and restores the mainline
NFC driver.

## Credits

This repo only packages and integrates other people's work — see
[NOTICE.md](NOTICE.md):

- kernel driver: [jr64/nxp-pn5xx](https://github.com/jr64/nxp-pn5xx)
- userspace stack: [StarGate01/linux_libnfc-nci](https://github.com/StarGate01/linux_libnfc-nci) (fork of NXP's stack)
- PC/SC bridge: [StarGate01/ifdnfc-nci](https://github.com/StarGate01/ifdnfc-nci)

## License

Packaging and glue in this repo: GPL-2.0. Vendored components retain their own
licenses (see `src/*/LICENSE*` and NOTICE.md).
