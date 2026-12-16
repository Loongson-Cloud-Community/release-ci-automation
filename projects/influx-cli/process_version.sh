#!/bin/bash
# influx-cli — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='influxdata'
readonly upstream_repo='influx-cli'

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

# 准备：克隆上游（版本号 = 上游 tag 原样）+ 依赖调整（与旧舰队一致）
rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"
cd "${build_root}"
go get go.etcd.io/bbolt@v1.3.12
go mod tidy

# 编译（v2.6 及更早走 go build 直出，其余版本走 make）+ 收集产物
major_ver="$(echo "${version#v}" | cut -d. -f1)"
minor_ver="$(echo "${version#v}" | cut -d. -f2)"
if [ "${major_ver}" -eq 2 ] && [ "${minor_ver}" -le 6 ]; then
    ldflags=" -X main.date=$(date -u +'%Y-%m-%dT%H:%M:%SZ') -X main.version=${version}"
    go build -ldflags "${ldflags}" -o bin/linux/loong64/ ./cmd/influx
else
    make
fi
cp bin/linux/loong64/influx "${package_root}/influx"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
