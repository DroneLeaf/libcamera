#!/bin/bash
#
# Builds the libcamera .deb packages inside the build image
# (leaf-fc-sitl-docker/Dockerfile.libcamera-build, or any Debian trixie +
# Raspberry Pi archive environment with the build dependencies installed).
#
# Raspberry Pi's source package for RPI_DEB_VERSION (orig tarball + debian/),
# checked against the SHA-256 sums pinned in rpi-base.env, plus leaf-changes.patch
# (this repository's `git diff BASE_TAG`), built with dpkg-buildpackage.
#
# Inputs, unpacked into /build/in by the image's entrypoint:
#   leaf/rpi-base.env   BASE_TAG, RPI_DEB_VERSION, the two SHA-256 sums, LEAF_REVISION
#   leaf-changes.patch  the changes to apply on top of Raspberry Pi's source
#   build-info.env      SOURCE_BRANCH, SOURCE_COMMIT, SOURCE_DIRTY, PATCH_SHA256,
#                       CHANGELOG_NAME, CHANGELOG_EMAIL, JOBS, RUN_TESTS
# Output: a tar of the built files on stdout. Everything else goes to stderr.
set -euo pipefail

# Keep stdout for the output tar only.
exec 3>&1 1>&2

INPUT_DIR=/build/in
# shellcheck source=/dev/null
. "${INPUT_DIR}/leaf/rpi-base.env"
# shellcheck source=/dev/null
. "${INPUT_DIR}/build-info.env"

UPSTREAM_VERSION="${RPI_DEB_VERSION%-*}"
PACKAGE_VERSION="${RPI_DEB_VERSION}+leaf${LEAF_REVISION}"
POOL_URL=http://archive.raspberrypi.com/debian/pool/main/libc/libcamera
ORIG_TARBALL="libcamera_${UPSTREAM_VERSION}.orig.tar.xz"
DEBIAN_TARBALL="libcamera_${RPI_DEB_VERSION}.debian.tar.xz"

step() { echo; echo "──── $* ────"; }

step "Raspberry Pi source package ${RPI_DEB_VERSION}"
cd /build
curl -fsSLO "${POOL_URL}/${ORIG_TARBALL}"
curl -fsSLO "${POOL_URL}/${DEBIAN_TARBALL}"
sha256sum -c - <<EOF
${RPI_ORIG_SHA256}  ${ORIG_TARBALL}
${RPI_DEBIAN_SHA256}  ${DEBIAN_TARBALL}
EOF

mkdir source
tar -xJf "${ORIG_TARBALL}" -C source --strip-components=1
tar -xJf "${DEBIAN_TARBALL}" -C source
cd source

step "Applying leaf-changes.patch (sha256 ${PATCH_SHA256})"
git apply --stat "${INPUT_DIR}/leaf-changes.patch"
git apply --whitespace=nowarn "${INPUT_DIR}/leaf-changes.patch"

# libcamera reports this string at startup ("libcamera v..."), so a camera log
# shows which build is installed. Only the part before the first '+' is used
# for the library version, so this does not change the soname.
RPI_VERSION_STRING="$(cat .tarball-version)"
printf '%s+leaf%s\n' "${RPI_VERSION_STRING}" "${LEAF_REVISION}" > .tarball-version
echo "libcamera version string: $(cat .tarball-version)"

DIRTY_NOTE=""
[ "${SOURCE_DIRTY}" = "true" ] && DIRTY_NOTE=" plus uncommitted changes"
DEBFULLNAME="${CHANGELOG_NAME}" DEBEMAIL="${CHANGELOG_EMAIL}" \
    dch --newversion "${PACKAGE_VERSION}" --distribution trixie --force-distribution \
    "Add Sony IMX585 support: DroneLeaf/libcamera ${SOURCE_BRANCH} at ${SOURCE_COMMIT}${DIRTY_NOTE} (patch sha256 ${PATCH_SHA256})."
built_version="$(dpkg-parsechangelog -S Version)"
[ "${built_version}" = "${PACKAGE_VERSION}" ] \
    || { echo "debian/changelog version is ${built_version}, expected ${PACKAGE_VERSION}" >&2; exit 1; }

step "dpkg-buildpackage ${PACKAGE_VERSION} (jobs=${JOBS}, tests=${RUN_TESTS})"
BUILD_OPTIONS="parallel=${JOBS}"
[ "${RUN_TESTS}" = "true" ] || BUILD_OPTIONS="${BUILD_OPTIONS} nocheck"
# -B: architecture-specific packages only (skips libcamera-doc and its doxygen
# toolchain). -us -uc: unsigned; the apt repository signs what it publishes.
DEB_BUILD_OPTIONS="${BUILD_OPTIONS}" dpkg-buildpackage -B -us -uc

step "Built"
cd /build
ls -l ./*.deb ./*.buildinfo ./*.changes
tar -c ./*.deb ./*.buildinfo ./*.changes >&3
