#!/bin/bash
# minijinja — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='mitsuhiko'
readonly upstream_repo='minijinja'
readonly triple_libc='loongarch64-unknown-linux-gnu'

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

# 准备：克隆上游（版本号 = 上游 tag 原样）
rm -rf "${build_root}"
git clone -b "${version}" --depth=1 \
    "https://github.com/${upstream_owner}/${upstream_repo}" "${build_root}"

# 编译 + 打包（与旧舰队 build.sh 构建逻辑一致）
cd "${build_root}"
cargo build --release --locked -p minijinja-cli
pkg="minijinja-cli-${triple_libc}"
mkdir -p ".build/${pkg}"
cp target/release/minijinja-cli ".build/${pkg}/"
cp CHANGELOG.md README.md LICENSE ".build/${pkg}/"
(
    cd .build
    tar czvf "${package_root}/${pkg}.tar.gz" "${pkg}"
)

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
