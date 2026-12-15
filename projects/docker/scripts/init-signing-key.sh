#!/usr/bin/env bash
set -euo pipefail

PLATFORM_NAME="${1:-anolis-23}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORM_FILE="${ROOT_DIR}/platforms/${PLATFORM_NAME}.env"

[[ -f "${PLATFORM_FILE}" ]] || {
    echo "error: platform not found: ${PLATFORM_FILE}" >&2
    exit 1
}

# shellcheck disable=SC1090
source "${PLATFORM_FILE}"

KEY_DIR="${SIGNING_KEY_DIR:-${ROOT_DIR}/secrets/gpg}"
GNUPGHOME="${KEY_DIR}/gnupg"
FINGERPRINT_FILE="${KEY_DIR}/fingerprint"

umask 077
mkdir -p "${KEY_DIR}" "${GNUPGHOME}"
chmod 700 "${KEY_DIR}" "${GNUPGHOME}"
export GNUPGHOME

if [[ -s "${FINGERPRINT_FILE}" ]]; then
    fingerprint="$(cat "${FINGERPRINT_FILE}")"
    if gpg --batch --list-secret-keys "${fingerprint}" >/dev/null 2>&1; then
        printf '%s\n' "${fingerprint}"
        exit 0
    fi
fi

identity="${SIGNING_IDENTITY:-LoongArch Docker Packages <docker@loongarch.cn>}"
echo "creating signing key: ${identity}" >&2
gpg --batch \
    --pinentry-mode loopback \
    --passphrase '' \
    --quick-generate-key "${identity}" rsa4096 sign 0

fingerprint="$(
    gpg --batch --with-colons --list-keys "${identity}" \
        | awk -F: '$1 == "fpr" { print $10; exit }'
)"
[[ -n "${fingerprint}" ]] || {
    echo "error: failed to read signing fingerprint" >&2
    exit 1
}

gpg --batch --armor --export "${fingerprint}" > "${KEY_DIR}/public.asc"
gpg --batch --armor --export-secret-keys "${fingerprint}" > "${KEY_DIR}/secret.asc"
printf '%s\n' "${fingerprint}" > "${FINGERPRINT_FILE}"
{
    printf 'identity=%s\n' "${identity}"
    printf 'fingerprint=%s\n' "${fingerprint}"
    printf 'created_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'expires=never\n'
} > "${KEY_DIR}/key-info.txt"

chmod 600 "${KEY_DIR}/secret.asc" "${FINGERPRINT_FILE}" "${KEY_DIR}/key-info.txt"
chmod 644 "${KEY_DIR}/public.asc"

printf '%s\n' "${fingerprint}"
