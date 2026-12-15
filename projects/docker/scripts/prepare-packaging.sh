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
PACKAGING_DIR="${ROOT_DIR}/build/upstream/docker-packaging-${DOCKER_PACKAGING_REF}"
PATCH_DIR="${ROOT_DIR}/${PATCH_SET}"

mkdir -p "$(dirname "${PACKAGING_DIR}")"

if [[ ! -d "${PACKAGING_DIR}/.git" ]]; then
    echo "fetching docker/packaging ${DOCKER_PACKAGING_REF}" >&2
    git init -q "${PACKAGING_DIR}"
    git -C "${PACKAGING_DIR}" remote add origin "${DOCKER_PACKAGING_REPO}"
    git -C "${PACKAGING_DIR}" fetch --depth=1 origin "${DOCKER_PACKAGING_REF}"
    git -C "${PACKAGING_DIR}" checkout -q --detach FETCH_HEAD
fi

actual_ref="$(git -C "${PACKAGING_DIR}" rev-parse HEAD)"
if [[ "${actual_ref}" != "${DOCKER_PACKAGING_REF}" ]]; then
    echo "error: unexpected docker/packaging commit ${actual_ref}" >&2
    exit 1
fi

shopt -s nullglob
patches=("${PATCH_DIR}"/*.patch)
shopt -u nullglob

for patch in "${patches[@]}"; do
    if git -C "${PACKAGING_DIR}" apply --reverse --check "${patch}" >/dev/null 2>&1; then
        continue
    fi
    echo "applying ${patch}" >&2
    git -C "${PACKAGING_DIR}" apply "${patch}"
done

# Docker's official Dockerfile frontend image has no linux/loong64 manifest.
# Replace the image after patches so all package Dockerfiles use the LCR mirror.
dockerfile_frontend="${DOCKERFILE_FRONTEND:-lcr.loongnix.cn/docker/dockerfile:1}"
find "${PACKAGING_DIR}" -type f \( -name "Dockerfile" -o -name "*.Dockerfile" \) \
    -exec sed -i "1s|^# syntax=.*|# syntax=${dockerfile_frontend}|" {} +

printf '%s\n' "${PACKAGING_DIR}"
