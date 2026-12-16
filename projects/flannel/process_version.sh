#!/bin/bash
# flannel — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='flannel-io'
readonly upstream_repo='flannel'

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

# 准备：克隆上游（版本号 = 上游 tag 原样）
rm -rf "${build_root}"
git clone -b "${version}" --depth=1 \
    "https://github.com/${upstream_owner}/${upstream_repo}" "${build_root}"

# 编译（补丁为 Makefile 增加 tar.gz-loong64 目标）+ 收集产物
cd "${build_root}"
git apply "${patches}"/*.patch
# 原生编译 loong64 flanneld，打包成 dist/flannel-<TAG>-linux-loong64.tar.gz
make tar.gz-loong64
cp -a dist/*.tar.gz "${package_root}/"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
