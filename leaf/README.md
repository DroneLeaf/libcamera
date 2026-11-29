# DroneLeaf build tooling

The DroneLeaf changes to libcamera (currently Sony IMX585 support) are
built as Debian packages that replace Raspberry Pi's own libcamera on the Pi.

- `rpi-base.env`: the Raspberry Pi release these changes sit on (`BASE_TAG`,
  `RPI_DEB_VERSION` and its source package SHA-256 sums) and `LEAF_REVISION`.
  Packages are versioned `${RPI_DEB_VERSION}+leaf${LEAF_REVISION}`.
- `build-debs.sh`: runs on Debian trixie with the Raspberry Pi archive and the
  build dependencies installed. It downloads Raspberry Pi's source
  package, verifies it, applies `git diff BASE_TAG` of this repository (minus
  this directory) and runs `dpkg-buildpackage -B`.

On the arm64 build server that environment is the published image
`ghcr.io/droneleaf/droneleaf-sitl:libcamera-trixie` (`Dockerfile.libcamera-build`
in leaf-fc-sitl-docker), pulled and run by the HEAR_CLI program
`libcamera_compile_at_server`.
