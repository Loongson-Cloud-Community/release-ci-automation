#!/bin/bash
# pyroscope — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='grafana'
readonly upstream_repo='pyroscope'

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly patches="${workspace}/patches"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly build_root="/build/${upstream_repo}-${version}"

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}"

# 准备：克隆上游（版本号 = 上游 tag 原样）+ UI 依赖安装 + loong64 binding 补丁
rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"
cd "${build_root}/ui"
yarn install --immutable
"${patches}/patch.sh" "${build_root}"

# 构建：UI（yarn）+ Go 双二进制（make go/bin），与旧舰队一致
yarn build
cd "${build_root}"
IMAGE_TAG="${version}" make go/bin

cp "${build_root}/pyroscope" "${build_root}/profilecli" "${package_root}/"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
