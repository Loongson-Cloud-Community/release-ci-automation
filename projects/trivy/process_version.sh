#!/bin/bash
# trivy — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='aquasecurity'
readonly upstream_repo='trivy'

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly build_root="/build/${upstream_repo}-${version}"

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}"

# 准备：克隆上游（版本号 = 上游 tag 原样），拷入本地 goreleaser 配置
rm -rf "${build_root}"
git clone -b "${version}" --depth=1 \
    "https://github.com/${upstream_owner}/${upstream_repo}" "${build_root}"
cp "${workspace}/config/goreleaser.yml" "${build_root}/"

# 编译（goreleaser 按本地配置出 deb/rpm/tar.gz）+ 收集产物
cd "${build_root}"
goreleaser release --clean --skip=publish --skip=docker --skip=sign --skip=validate
cp -a dist/*.deb "${package_root}/"
cp -a dist/*.rpm "${package_root}/"
cp -a dist/*.tar.gz "${package_root}/"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
