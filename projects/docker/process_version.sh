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

# 要构建的发行版平台（对应 platforms/<name>.env 与 releases/<name>/ 锁文件）。
# 注意：平台名与循环变量用小写，避免与锁文件 source 进来的 PLATFORM 冲突。
readonly platforms=(
    "anolis-23"
    "loongnix-server-23"
    "openeuler-24.03"
)

readonly workspace="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${workspace}"

echo "   🏢 Org:   docker"
echo "   📦 Proj:  docker"
echo "   🏷️  Ver:   ${version}"

# ── 幂等：清理旧产物（循环外执行一次；放循环内会删掉前序发行版已收集的 RPM） ──
readonly package_root="${workspace}/dists/${version}"
rm -rf "${package_root}"

for platform in "${platforms[@]}"; do
    # ── 版本锁文件：已锁定则复用（可复现），否则解析生成 ──────────────
    release_file="${workspace}/releases/${platform}/docker-${version}.env"
    if [[ -f "${release_file}" ]]; then
        echo "📦 [Resolve] 使用已有锁文件 ${release_file}"
    else
        echo "📦 [Resolve] 解析 Docker ${version} 组件版本（${platform}）..."
        mkdir -p "$(dirname "${release_file}")"
        "${workspace}/scripts/resolve-release.sh" "${version}" "${platform}" > "${release_file}"
    fi

    # shellcheck disable=SC1090
    source "${release_file}"
    release_id="docker-${DOCKER_VERSION}-${PACKAGE_DISTRO}-${RPM_ARCH}-r${PKG_RPM_RELEASE}"
    release_dir="${workspace}/out/releases/${release_id}"

    # ── 幂等：清理该发行版旧产物 ────────────────────────────────────
    rm -rf "${release_dir}"

    # ── 构建 → 校验（不签名、不生成元数据） ─────────────────────────
    echo "🔨 [Build] 构建 Docker ${DOCKER_VERSION} RPM（${platform}）..."
    "${workspace}/scripts/build-release.sh" "${release_file}"
    "${workspace}/scripts/verify-release.sh" "${release_file}"

    # ── 收集产物：仅 RPM 包，平铺到 dists/{version}/ ────────────────
    #    文件名靠 dist tag 区分发行版（.an23 / .lns23 / .oe2403sp4），不会互撞
    mkdir -p "${package_root}"
    find "${release_dir}" -type f -name '*.rpm' -exec cp -a {} "${package_root}/" \;
done

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
