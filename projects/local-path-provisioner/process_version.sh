#!/bin/bash
# local-path-provisioner — 宿主机入口（build.entry 覆盖：项目以 docker buildx
# 在容器内构建二进制，自管 docker 用法，不套默认 builder 容器）
# 约定：$1=版本号（裸版本），产物输出到 <项目目录>/dists/{version}/（平铺）
set -euo pipefail

readonly version="${1#v}"
readonly org='rancher'
readonly proj='local-path-provisioner'

readonly project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly files="${project_dir}/files"
readonly dists="${project_dir}/dists"
readonly package_root="${dists}/${version}"
readonly source_root="${project_dir}/build/${proj}-${version}"

echo "   🏢 Org:   ${org}"
echo "   📦 Proj:  ${proj}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${org}/${proj} ${version}..."

# 准备：克隆上游（上游 tag = v + 版本号）
rm -rf "${source_root}"
git clone --branch "v${version}" --depth=1 \
    "https://github.com/${org}/${proj}" "${source_root}"

# 构建：拷入本地 files/ 覆盖脚本，用上游 Dockerfile 的 binary 目标构建
# （docker buildx，使用机器默认引擎）
cp "${files}/Dockerfile" "${source_root}/"
cp "${files}/scripts/build" "${files}/scripts/version" "${source_root}/scripts/"
cd "${source_root}"
docker buildx build -f Dockerfile --target binary --output "type=local,dest=./bin" .

# 收集产物（bin/ 顶层文件，平铺到 dists/{version}/）
rm -rf "${package_root}"
mkdir -p "${package_root}"
find bin -maxdepth 1 -type f -exec cp -a {} "${package_root}/" \;

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
