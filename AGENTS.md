# RDP-Linux project notes for coding agents

## Important commands

- Initialize Buildroot: `./scripts/build.sh setup`
- Initialize the workstation experiment: `RDPLINUX_DEFCONFIG=rdplinux_workstation_x86_64_defconfig ./scripts/build.sh setup`
- Build image: `./scripts/build.sh build`
- Package release artifact: `RELEASE_VERSION=dev ./scripts/package-release.sh`
- Inspect paths: `./scripts/build.sh shell`

## Project constraints

- Do not commit passwords, tokens, Wi-Fi credentials, or real private RDP credentials.
- Do not put the user's real RDP password into configs, docs, workflows, or git history.
- The target machine is Legacy BIOS only; do not make the image UEFI-only.
- The project intentionally uses Buildroot and does not build on top of antiX.
- First graphics milestone is Xorg + FreeRDP X11; SDL3/DRM is a later experimental flavor.
- Keep the runtime minimal; do not add NetworkManager/systemd/desktop packages without explicit discussion.

## Verification

Before committing config changes, at minimum run:

```sh
./scripts/build.sh setup
```

For script changes, run shell syntax checks:

```sh
sh -n scripts/*.sh
sh -n buildroot-external/board/rdplinux/rootfs_overlay/usr/bin/*
sh -n buildroot-external/board/rdplinux/rootfs_overlay/etc/init.d/S99rdplinux
```

Full builds may take a long time, so use CI for complete validation when appropriate.
