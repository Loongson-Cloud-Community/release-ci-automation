#!/bin/bash
# ci-test — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly org='loongarch64-releases'
readonly proj='ci-test'
readonly proj_name="${proj}-${version}"

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"

echo "   🏢 Org:   ${org}"
echo "   📦 Proj:  ${proj}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${org}/${proj} ${version}..."
mkdir -p "${package_root}"

cat > "${package_root}/${proj_name}.txt" <<EOF
name: ${proj}
version: ${version}
arch: $(uname -m)
built-at: $(date -u +%Y-%m-%dT%H:%M:%SZ)
EOF

tar -czf "${package_root}/${proj_name}-linux-loong64.tar.gz" \
    -C "${package_root}" "${proj_name}.txt"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
