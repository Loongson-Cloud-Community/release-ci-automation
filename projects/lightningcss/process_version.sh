#!/bin/bash
# lightningcss — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
# 双 libc 合并构建（swc 同构）：单镜像双 target，产 liblightningcss_node_{gnu,musl}.so
set -euo pipefail

readonly version="$1"
readonly upstream_owner='parcel-bundler'
readonly upstream_repo='lightningcss'
readonly -a libcs=(gnu musl)

readonly workspace="/workspace"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly build_root="/build/${upstream_repo}-${version}"

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}"

rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"
cd "${build_root}"

# 上游 rust-toolchain.toml 若锁定工具链，target std 按锁定安装（tailwindcss 教训）
rustup target add loongarch64-unknown-linux-gnu loongarch64-unknown-linux-musl

for libc in "${libcs[@]}"; do
    target="loongarch64-unknown-linux-${libc}"
    extra_env=()
    if [ "${libc}" = musl ]; then
        extra_env=(CC_loongarch64_unknown_linux_musl=musl-gcc)
    fi
    env RUSTFLAGS="-C target-feature=+lsx,+lasx" "${extra_env[@]}" \
        cargo build --release --target "${target}" -p lightningcss_node
    cp "target/${target}/release/liblightningcss_node.so" \
        "${package_root}/liblightningcss_node_${libc}.so"
done

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
