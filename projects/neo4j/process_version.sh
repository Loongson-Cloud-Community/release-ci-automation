#!/bin/bash
# neo4j — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"   # 裸版本号（如 5.26.33）
readonly upstream_owner='neo4j'
readonly upstream_repo='neo4j'

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly patches="${workspace}/patches"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly build_root="/build/${upstream_repo}-${version}"

# 修旧舰队失败点：Maven javac Too many open files——容器内尽力提升 nofile
# （机器环境由机器统一提供，这里只做进程级提升）
ulimit -n 65535 2>/dev/null || true

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}"

# 准备：克隆上游（版本号 = 上游 tag 原样）+ 补丁（os-maven-plugin 版本、
# loongarch64 架构识别）
rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"
"${patches}/patch.sh" "${build_root}"

# 构建 + 收集产物（与旧舰队一致）
cd "${build_root}"
mvn clean install -DskipTests -T1C

build_out="${build_root}/packaging/standalone/target/neo4j-community-${version}-SNAPSHOT-unix.tar.gz"
cp "${build_out}" "${package_root}/"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
