#!/bin/bash
# kubelet — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='kubernetes'
readonly upstream_repo='kubernetes'
readonly component='kubelet'

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly build_root="/build/${upstream_repo}-${version}"

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo}:${component} ${version}..."
mkdir -p "${package_root}"

# 准备：克隆上游（版本号 = 上游 tag 原样，kubernetes monorepo 浅克隆）
rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"

# 编译 + 收集产物（与旧舰队一致：make all WHAT=cmd/kubelet）
cd "${build_root}"
make all WHAT=cmd/${component} GOFLAGS=-v GOGCFLAGS="-N -l"
cp "_output/local/go/bin/${component}" "${package_root}/${component}"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
