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
release_id="docker-${DOCKER_VERSION}-${PACKAGE_DISTRO}-${RPM_ARCH}-r${PKG_RPM_RELEASE}"
release_dir="${ROOT_DIR}/out/releases/${release_id}"
packages_dir="${release_dir}/Packages"

[[ -d "${packages_dir}" ]] || {
    echo "error: RPM release not found: ${release_dir}; run build-release.sh first" >&2
    exit 1
}

mapfile -t rpms < <(find "${packages_dir}" -maxdepth 1 -type f -name "*.rpm" | sort)
[[ ${#rpms[@]} -eq 7 ]] || {
    echo "error: expected 7 RPMs in ${packages_dir}, found ${#rpms[@]}" >&2
    exit 1
}

"${ROOT_DIR}/scripts/init-signing-key.sh" "${PLATFORM}" >/dev/null
key_dir="${SIGNING_KEY_DIR:-${ROOT_DIR}/secrets/gpg}"
fingerprint="$(cat "${key_dir}/fingerprint")"

echo "signing RPMs with ${fingerprint}" >&2
docker run --rm \
    --platform "linux/${GO_ARCH}" \
    -v "${packages_dir}:/rpms" \
    -v "${key_dir}:/keys:ro" \
    -e "GPG_FPR=${fingerprint}" \
    "${DISTRO_IMAGE}" \
    bash -lc '
        set -e
        dnf install -y rpm-sign >/dev/null
        cp -a /keys/gnupg /tmp/gnupg
        chown -R root:root /tmp/gnupg
        chmod 700 /tmp/gnupg
        export GNUPGHOME=/tmp/gnupg
        rpm --import /keys/public.asc
        rpmsign --addsign --define "_gpg_name ${GPG_FPR}" /rpms/*.rpm
        rpm --checksig /rpms/*.rpm
    '
docker run --rm \
    --platform "linux/${GO_ARCH}" \
    -v "${packages_dir}:/rpms" \
    "${DISTRO_IMAGE}" \
    chown -R "$(id -u):$(id -g)" /rpms

(
    cd "${release_dir}"
    sha256sum Packages/*.rpm > SHA256SUMS
)

export GNUPGHOME="${key_dir}/gnupg"
gpg --batch --yes --armor --detach-sign \
    --local-user "${fingerprint}" \
    --output "${release_dir}/SHA256SUMS.asc" \
    "${release_dir}/SHA256SUMS"
cp "${key_dir}/public.asc" "${release_dir}/RPM-GPG-KEY-loongarch-docker"

echo "signed RPM release written to ${release_dir}" >&2
