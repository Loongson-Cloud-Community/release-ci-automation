#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <release.env>" >&2
    exit 2
fi

RELEASE_FILE="$1"
[[ -f "${RELEASE_FILE}" ]] || {
    echo "error: release file not found: ${RELEASE_FILE}" >&2
    exit 1
}
RELEASE_FILE="$(cd "$(dirname "${RELEASE_FILE}")" && pwd)/$(basename "${RELEASE_FILE}")"

# shellcheck disable=SC1090
source "${RELEASE_FILE}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OVERRIDE_FILE="${ROOT_DIR}/docker-bake.loongarch.hcl"
release_id="docker-${DOCKER_VERSION}-${PACKAGE_DISTRO}-${RPM_ARCH}-r${PKG_RPM_RELEASE}"
release_output="${ROOT_DIR}/out/releases/${release_id}"

[[ ! -e "${release_output}" ]] || {
    echo "error: release already exists: ${release_output}" >&2
    exit 1
}

PACKAGING_DIR="$("${ROOT_DIR}/scripts/prepare-packaging.sh" "${RELEASE_FILE}")"

[[ -f "${OVERRIDE_FILE}" ]] || {
    echo "error: bake override not found: ${OVERRIDE_FILE}" >&2
    exit 1
}

export LOCAL_PLATFORM=1
export GO_IMAGE
export GO_IMAGE_FULL
export GO_VERSION
export GO_IMAGE_VARIANT
export ALPINE_IMAGE

cd "${PACKAGING_DIR}"
common=(
    docker buildx bake
    -f docker-bake.hcl
    -f "${OVERRIDE_FILE}"
    --var "GO_IMAGE_FULL=${GO_IMAGE_FULL}"
    --var "ALPINE_IMAGE=${ALPINE_IMAGE}"
    --var "PKG_RPM_RELEASE=${PKG_RPM_RELEASE}"
)

echo "building containerd ${CONTAINERD_REF} with runc ${RUNC_REF}" >&2
"${common[@]}" \
    --var "PKG_REPO=${CONTAINERD_REPO}" \
    --var "PKG_REF=${CONTAINERD_REF}" \
    --var "RUNC_REF=${RUNC_REF}" \
    "pkg-containerd-${PACKAGE_DISTRO}"

echo "building Docker Engine ${ENGINE_REF}" >&2
"${common[@]}" \
    --var "PKG_REPO=${DOCKER_ENGINE_REPO}" \
    --var "PKG_REF=${ENGINE_REF}" \
    --var "DOCKER_VERSION=${DOCKER_VERSION}" \
    --var "DOCKER_PLATFORM_NAME=${DOCKER_PLATFORM_NAME}" \
    "pkg-docker-engine-${PACKAGE_DISTRO}"

echo "building Docker CLI ${CLI_REF}" >&2
"${common[@]}" \
    --var "PKG_REPO=${DOCKER_CLI_REPO}" \
    --var "PKG_REF=${CLI_REF}" \
    --var "DOCKER_VERSION=${DOCKER_VERSION}" \
    --var "DOCKER_PLATFORM_NAME=${DOCKER_PLATFORM_NAME}" \
    "pkg-docker-cli-${PACKAGE_DISTRO}"

echo "building Docker Buildx ${BUILDX_REF}" >&2
"${common[@]}" \
    --var "PKG_REPO=${BUILDX_REPO}" \
    --var "PKG_REF=${BUILDX_REF}" \
    "pkg-buildx-${PACKAGE_DISTRO}"

echo "building Docker Compose ${COMPOSE_REF}" >&2
"${common[@]}" \
    --var "PKG_REPO=${COMPOSE_REPO}" \
    --var "PKG_REF=${COMPOSE_REF}" \
    "pkg-compose-${PACKAGE_DISTRO}"

meta_rpm="$("${ROOT_DIR}/scripts/build-meta-rpm.sh" "${RELEASE_FILE}")"

mapfile -t built_rpms < <(
    find "${PACKAGING_DIR}/bin/pkg" -type f -name "*.rpm" | sort
)
[[ ${#built_rpms[@]} -eq 6 ]] || {
    echo "error: expected 6 component RPMs, found ${#built_rpms[@]}" >&2
    exit 1
}

mkdir -p "${ROOT_DIR}/out/releases"
staging_root="$(mktemp -d "${ROOT_DIR}/out/.release-${release_id}.XXXXXX")"
cleanup() {
    rm -rf -- "${staging_root}"
}
trap cleanup EXIT

release_stage="${staging_root}/Packages"
mkdir -p "${release_stage}"
cp "${built_rpms[@]}" "${release_stage}/"
cp "${meta_rpm}" "${release_stage}/"
cp "${RELEASE_FILE}" "${staging_root}/release.env"

(
    cd "${staging_root}"
    sha256sum Packages/*.rpm > SHA256SUMS
)

mv "${staging_root}" "${release_output}"
trap - EXIT

echo "RPM release written to ${release_output}" >&2

