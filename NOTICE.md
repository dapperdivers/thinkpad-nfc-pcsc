# NOTICE

This repository packages and integrates third-party components. It is a
build/packaging harness; the substantive code belongs to the projects below.
Each vendored tree under `src/` retains its upstream license file.

## Vendored components (pinned upstream commits)

### nxp-pn5xx
- upstream: https://github.com/jr64/nxp-pn5xx.git
- commit: `07411e0ce3445e7dcb970df1837f0ad74b7b0a7a`
- author: jr64 (fork of NXP/Trusted Logic driver) — GPL-2.0

### linux_libnfc-nci
- upstream: https://github.com/StarGate01/linux_libnfc-nci.git
- commit: `7ce9c8aad0e37850a49b6d8dcc22ae5c783268e7`
- author: StarGate01 (fork of NXPNFCLinux/linux_libnfc-nci) — Apache-2.0 / NXP

### ifdnfc-nci
- upstream: https://github.com/StarGate01/ifdnfc-nci.git
- commit: `0ce62310736ff25c907373bfe84480f8c66ae01f`
- author: StarGate01 (based on nfc-tools/ifdnfc) — GPL-3.0

## This repository's own files

Packaging metadata, `build.sh`, CI workflows and docs are licensed GPL-2.0.
