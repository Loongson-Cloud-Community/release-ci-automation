#!/bin/bash
# ollama — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='ollama'
readonly upstream_repo='ollama'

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
cd "${build_root}"

# llama-server CPU 运行时（llama.cpp 经 FetchContent 拉取，产物 dist/lib/ollama；
# 与上游 Dockerfile llama-server-cpu 阶段同款流程）。
# GGML_CPU_ALL_VARIANTS=OFF：llama.cpp 的多变体机制不支持 loongarch64
# （configure 会直接报错），关闭即旧补丁「排除 loongarch 多变体」的效果
cmake -S llama/server --preset cpu -DGGML_CPU_ALL_VARIANTS=OFF
cmake --build build/llama-server-cpu -j "$(nproc)"
cmake --install build/llama-server-cpu --component llama-server --strip
# OpenMP 运行库随包（与上游 Dockerfile 同款拷贝逻辑）
for lib in /usr/lib64/libgomp.so* /usr/lib64/libomp.so*; do
    [ -e "$lib" ] && cp -a "$lib" dist/lib/ollama/ || true
done

# ollama 主程序（Go；工具链经 GOTOOLCHAIN=auto 按 go.mod 拉取，
# 版本注入与上游 scripts/env.sh 一致）
go build -trimpath -buildmode=pie \
    -ldflags "-w -s -X=github.com/ollama/ollama/version.Version=${version#v} -X=github.com/ollama/ollama/server.mode=release" \
    -o dist/bin/ollama .

# 打包 bin + lib（产物形态与旧舰队一致：ollama-linux-loongarch64.tar.zst）
tar -C dist -I 'zstd -19 -T0' -cf "${package_root}/ollama-linux-loongarch64.tar.zst" bin lib

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
