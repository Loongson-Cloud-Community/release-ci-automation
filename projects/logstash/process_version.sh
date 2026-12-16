#!/bin/bash
# logstash — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
# 重打包流程：官方 x86_64 发行包 → 替换为 loong64 JDK（openEuler 包）与
# 支持 loongarch 的 jruby → 重打 tar
set -euo pipefail

readonly version="$1"   # 裸版本号（如 9.6.0）
readonly upstream_owner='elastic'
readonly upstream_repo='logstash'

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

# 准备：下载官方 x86_64 发行包（旧舰队败点：版本未校验流入 URL 致 404，
# 新流水线版本检测已带校验）+ 补丁（换 loong64 JDK / jruby）
rm -rf "${build_root}"
mkdir -p "${build_root}"
wget -O "/build/${version}.tar.gz" --tries=5 --timeout=60 --retry-connrefused \
    "https://artifacts.elastic.co/downloads/${upstream_repo}/${upstream_repo}-${version}-linux-x86_64.tar.gz"
tar -xzf "/build/${version}.tar.gz" -C "${build_root}" --strip-components=1

"${patches}/patch.sh" "${build_root}" "${version}"

# 打包（产物形态与旧舰队一致）
tar -czf "${package_root}/${upstream_repo}-${version}-linux-loongarch64.tar.gz" \
    -C /build "${upstream_repo}-${version}"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
