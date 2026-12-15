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

# shellcheck disable=SC1090
source "${RELEASE_FILE}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OVERRIDE_FILE="${ROOT_DIR}/docker-bake.loongarch.hcl"

PACKAGING_DIR="$("${ROOT_DIR}/scripts/prepare-packaging.sh" "${RELEASE_FILE}")"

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

"${common[@]}" \
    --var "PKG_REPO=${CONTAINERD_REPO}" \
    --var "PKG_REF=${CONTAINERD_REF}" \
    --var "RUNC_REF=${RUNC_REF}" \
    "verify-containerd-${PACKAGE_DISTRO}"

"${common[@]}" \
    --var "PKG_REPO=${DOCKER_ENGINE_REPO}" \
    --var "PKG_REF=${ENGINE_REF}" \
    --var "DOCKER_VERSION=${DOCKER_VERSION}" \
    --var "DOCKER_PLATFORM_NAME=${DOCKER_PLATFORM_NAME}" \
    "verify-docker-engine-${PACKAGE_DISTRO}"

"${common[@]}" \
    --var "PKG_REPO=${DOCKER_CLI_REPO}" \
    --var "PKG_REF=${CLI_REF}" \
    --var "DOCKER_VERSION=${DOCKER_VERSION}" \
    --var "DOCKER_PLATFORM_NAME=${DOCKER_PLATFORM_NAME}" \
    "verify-docker-cli-${PACKAGE_DISTRO}"

"${common[@]}" \
    --var "PKG_REPO=${BUILDX_REPO}" \
    --var "PKG_REF=${BUILDX_REF}" \
    "verify-buildx-${PACKAGE_DISTRO}"

"${common[@]}" \
    --var "PKG_REPO=${COMPOSE_REPO}" \
    --var "PKG_REF=${COMPOSE_REF}" \
    "verify-compose-${PACKAGE_DISTRO}"

meta_rpm="$("${ROOT_DIR}/scripts/build-meta-rpm.sh" "${RELEASE_FILE}")"
rpm -qpR "${meta_rpm}" >/dev/null

