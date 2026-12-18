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
PACKAGING_DIR="$("${ROOT_DIR}/scripts/prepare-packaging.sh" "${RELEASE_FILE}")"
PKG_ROOT="${PACKAGING_DIR}/bin/pkg"
META_NAME="docker-${DOCKER_VERSION}"
mkdir -p "${ROOT_DIR}/build/meta-rpm"
WORK_DIR="$(mktemp -d "${ROOT_DIR}/build/meta-rpm/${META_NAME}.XXXXXX")"
SPEC_FILE="${WORK_DIR}/${META_NAME}.spec"

component_specs=(
    "containerd:containerd.io"
    "docker-engine:docker-ce"
    "docker-engine:docker-ce-rootless-extras"
    "docker-cli:docker-ce-cli"
    "buildx:docker-buildx-plugin"
    "compose:docker-compose-plugin"
)

find_rpm() {
    local dir="$1"
    local name="$2"
    local matches=()
    # 按发行版子目录限定：多发行版并存时（bin/pkg/<pkg>/<distro>/）只统计本次构建的
    mapfile -t matches < <(
        find "${PKG_ROOT}/${dir}" -type f -name "${name}-[0-9]*.rpm" \
            -path "*/${PACKAGE_DISTRO}/*" | sort
    )
    [[ ${#matches[@]} -eq 1 ]] || {
        echo "error: expected one ${name} RPM under ${PKG_ROOT}/${dir}, found ${#matches[@]}" >&2
        exit 1
    }
    printf '%s\n' "${matches[0]}"
}

requires=()
for spec in "${component_specs[@]}"; do
    dir="${spec%%:*}"
    name="${spec#*:}"
    rpm_file="$(find_rpm "${dir}" "${name}")"
    actual_name="$(rpm -qp --qf '%{NAME}' "${rpm_file}")"
    evr="$(rpm -qp --qf '%{EPOCHNUM}:%{VERSION}-%{RELEASE}' "${rpm_file}")"
    requires+=("Requires: ${actual_name} = ${evr}")
done

components_content="$(printf '%s\n' "${requires[@]}")"

cat > "${SPEC_FILE}" <<EOF
%global debug_package %{nil}

Name: ${META_NAME}
Version: 1
Release: ${PKG_RPM_RELEASE}%{?dist}
Summary: Verified Docker ${DOCKER_VERSION} component bundle
License: Apache-2.0
BuildArch: noarch
AutoReqProv: no

$(printf '%s\n' "${requires[@]}")

%description
Installs the verified Docker ${DOCKER_VERSION} component set for
${DISTRO_RELEASE} ${DISTRO_ID} on ${RPM_ARCH}.

%install
mkdir -p %{buildroot}%{_docdir}/${META_NAME}
cat > %{buildroot}%{_docdir}/${META_NAME}/components.txt <<'COMPONENTS'
${components_content}
COMPONENTS

%files
%{_docdir}/${META_NAME}/components.txt

%changelog
* $(LC_ALL=C date '+%a %b %d %Y') LoongArch Docker Release Builder <docker@loongarch.cn> - 1-${PKG_RPM_RELEASE}
- Verified Docker ${DOCKER_VERSION} component bundle
EOF

echo "building meta package ${META_NAME}" >&2
docker run --rm \
    --platform "linux/${GO_ARCH}" \
    -e RPM_DIST="${RPM_DIST:-}" \
    -v "${WORK_DIR}:/work" \
    "${DISTRO_IMAGE}" \
    bash -lc '
        set -e
        dnf install -y rpm-build >/dev/null
        dist_args=()
        if [ -n "${RPM_DIST}" ]; then
            dist_args=(--define "dist ${RPM_DIST}")
        fi
        rpmbuild --define "_topdir /work/rpmbuild" "${dist_args[@]}" -bb "/work/'"${META_NAME}"'.spec"
    ' >&2

meta_rpm="$(
    find "${WORK_DIR}/rpmbuild/RPMS" -type f -name "${META_NAME}-*.rpm" | sort | tail -n 1
)"
[[ -n "${meta_rpm}" ]] || {
    echo "error: meta RPM was not produced" >&2
    exit 1
}

mkdir -p "${ROOT_DIR}/build/meta-rpm"
output="${ROOT_DIR}/build/meta-rpm/$(basename "${meta_rpm}")"
cp -f "${meta_rpm}" "${output}"
printf '%s\n' "${output}"
