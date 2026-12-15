#!/bin/bash
# docker — 自包含构建入口（$1=Docker 版本号，如 29.10.1）
#
# 与默认构建约定不同：本项目由 build.entry 覆盖，在宿主机直接执行
# （项目自身通过 docker buildx bake 在容器内构建 RPM，不能再套 builder 容器）。
# 契约不变：产物必须落 dists/{version}/，且平铺为文件（不含子目录）。
set -euo pipefail

readonly version="${1:?usage: $0 <docker-version>}"
readonly PLATFORM="anolis-23"

readonly workspace="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${workspace}"

echo "   🏢 Org:   docker"
echo "   📦 Proj:  docker"
echo "   🏷️  Ver:   ${version}"

# ── 签名密钥 fail-fast 检查（发布策略：仅发布签名 RPM 包） ──────────
SIGNING_KEY_DIR="${SIGNING_KEY_DIR:-}"
if [[ -z "${SIGNING_KEY_DIR}" ]]; then
    for candidate in "${workspace}/secrets/gpg" "/ci/secrets/docker-gpg"; do
        if [[ -f "${candidate}/fingerprint" ]]; then
            SIGNING_KEY_DIR="${candidate}"
            break
        fi
    done
fi
[[ -n "${SIGNING_KEY_DIR}" && -f "${SIGNING_KEY_DIR}/fingerprint" ]] || {
    echo "❌ Error: GPG 签名密钥未就绪。" >&2
    echo "请将密钥材料（fingerprint/gnupg/public.asc/secret.asc）放到" >&2
    echo "  /ci/secrets/docker-gpg  或  ${workspace}/secrets/gpg" >&2
    echo "或通过 SIGNING_KEY_DIR 环境变量指定。禁止将密钥提交进 git。" >&2
    exit 1
}
export SIGNING_KEY_DIR

# ── 版本锁文件：已锁定则复用（可复现），否则解析生成 ──────────────
readonly release_file="${workspace}/releases/${PLATFORM}/docker-${version}.env"
if [[ -f "${release_file}" ]]; then
    echo "📦 [Resolve] 使用已有锁文件 ${release_file}"
else
    echo "📦 [Resolve] 解析 Docker ${version} 组件版本..."
    mkdir -p "$(dirname "${release_file}")"
    "${workspace}/scripts/resolve-release.sh" "${version}" "${PLATFORM}" > "${release_file}"
fi

# shellcheck disable=SC1090
source "${release_file}"
readonly release_id="docker-${DOCKER_VERSION}-${PACKAGE_DISTRO}-${RPM_ARCH}-r${PKG_RPM_RELEASE}"
readonly release_dir="${workspace}/out/releases/${release_id}"

# ── 幂等：清理旧产物 ──────────────────────────────────────────────
rm -rf "${release_dir}" "${workspace}/dists/${version}"

# ── 构建 → 校验 → 签名 ───────────────────────────────────────────
echo "🔨 [Build] 构建 Docker ${DOCKER_VERSION} RPM（${PLATFORM}）..."
"${workspace}/scripts/build-release.sh" "${release_file}"
"${workspace}/scripts/verify-release.sh" "${release_file}"
"${workspace}/scripts/sign-release.sh" "${release_file}"

# ── 收集产物（平铺到 dists/{version}/，作为 release 资产） ─────────
readonly package_root="${workspace}/dists/${version}"
mkdir -p "${package_root}"
find "${release_dir}" -type f -exec cp -a {} "${package_root}/" \;

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
