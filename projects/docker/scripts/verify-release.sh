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
# 绝对化（与 build-release.sh 一致）：脚本随后会 cd，相对路径会失效
RELEASE_FILE="$(cd "$(dirname "${RELEASE_FILE}")" && pwd)/$(basename "${RELEASE_FILE}")"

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
# bake HCL 变量通过环境变量覆盖（buildx 无 --var 参数，实测 env 覆盖生效）
export PKG_RPM_RELEASE
common=(
    docker buildx bake
    -f docker-bake.hcl
    -f "${OVERRIDE_FILE}"
)

PKG_REPO="${CONTAINERD_REPO}" \
PKG_REF="${CONTAINERD_REF}" \
RUNC_REF="${RUNC_REF}" \
"${common[@]}" \
    "verify-containerd-${PACKAGE_DISTRO}"

PKG_REPO="${DOCKER_ENGINE_REPO}" \
PKG_REF="${ENGINE_REF}" \
DOCKER_VERSION="${DOCKER_VERSION}" \
DOCKER_PLATFORM_NAME="${DOCKER_PLATFORM_NAME}" \
"${common[@]}" \
    "verify-docker-engine-${PACKAGE_DISTRO}"

PKG_REPO="${DOCKER_CLI_REPO}" \
PKG_REF="${CLI_REF}" \
DOCKER_VERSION="${DOCKER_VERSION}" \
DOCKER_PLATFORM_NAME="${DOCKER_PLATFORM_NAME}" \
"${common[@]}" \
    "verify-docker-cli-${PACKAGE_DISTRO}"

PKG_REPO="${BUILDX_REPO}" \
PKG_REF="${BUILDX_REF}" \
"${common[@]}" \
    "verify-buildx-${PACKAGE_DISTRO}"

PKG_REPO="${COMPOSE_REPO}" \
PKG_REF="${COMPOSE_REF}" \
"${common[@]}" \
    "verify-compose-${PACKAGE_DISTRO}"

meta_rpm="$("${ROOT_DIR}/scripts/build-meta-rpm.sh" "${RELEASE_FILE}")"
rpm -qpR "${meta_rpm}" >/dev/null

