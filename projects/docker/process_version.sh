#!/bin/bash
# docker — 自包含构建入口（$1=Docker 版本号，如 29.10.1）
#
# 与默认构建约定不同：本项目由 build.entry 覆盖，在宿主机直接执行
# （项目自身通过 docker buildx bake 在容器内构建 RPM，不能再套 builder 容器）。
# 契约不变：产物必须落 dists/{version}/，且平铺为文件（不含子目录）。
#
# 构建策略（用户指令）：不做包签名、不生成 repo 元数据，
# 仅上传构建成功的 RPM 包。
set -euo pipefail

readonly version="${1:?usage: $0 <docker-version>}"
# 注意：小写，避免与锁文件 source 进来的 PLATFORM 变量冲突
readonly platform="anolis-23"

readonly workspace="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${workspace}"

echo "   🏢 Org:   docker"
echo "   📦 Proj:  docker"
echo "   🏷️  Ver:   ${version}"

# ── buildx 驱动准备：bake 的 provenance attestation 需要 docker-container 驱动
# （默认 docker 驱动报 "Attestation is not supported for the docker driver"，
#   项目 README 的环境要求即 docker-container builder，这里自动准备。
#   官方 moby/buildkit 镜像无 loong64 manifest，须用 LCR 的 buildkitd 镜像） ──
readonly builder_name="docker-packaging-builder"
readonly buildkit_image="lcr.loongnix.cn/library/buildkit:latest"
if ! docker buildx inspect "${builder_name}" >/dev/null 2>&1; then
    echo "🔧 [Builder] 创建 docker-container buildx builder: ${builder_name}"
    docker buildx create --name "${builder_name}" --driver docker-container \
        --driver-opt "image=${buildkit_image}" >/dev/null
fi
export BUILDX_BUILDER="${builder_name}"

# ── 版本锁文件：已锁定则复用（可复现），否则解析生成 ──────────────
readonly release_file="${workspace}/releases/${platform}/docker-${version}.env"
if [[ -f "${release_file}" ]]; then
    echo "📦 [Resolve] 使用已有锁文件 ${release_file}"
else
    echo "📦 [Resolve] 解析 Docker ${version} 组件版本..."
    mkdir -p "$(dirname "${release_file}")"
    "${workspace}/scripts/resolve-release.sh" "${version}" "${platform}" > "${release_file}"
fi

# shellcheck disable=SC1090
source "${release_file}"
readonly release_id="docker-${DOCKER_VERSION}-${PACKAGE_DISTRO}-${RPM_ARCH}-r${PKG_RPM_RELEASE}"
readonly release_dir="${workspace}/out/releases/${release_id}"

# ── 幂等：清理旧产物 ──────────────────────────────────────────────
rm -rf "${release_dir}" "${workspace}/dists/${version}"

# ── 构建 → 校验（不签名、不生成元数据） ───────────────────────────
echo "🔨 [Build] 构建 Docker ${DOCKER_VERSION} RPM（${platform}）..."
"${workspace}/scripts/build-release.sh" "${release_file}"
"${workspace}/scripts/verify-release.sh" "${release_file}"

# ── 收集产物：仅 RPM 包，平铺到 dists/{version}/ ─────────────────
readonly package_root="${workspace}/dists/${version}"
mkdir -p "${package_root}"
find "${release_dir}" -type f -name '*.rpm' -exec cp -a {} "${package_root}/" \;

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
