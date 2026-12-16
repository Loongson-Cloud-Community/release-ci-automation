#!/bin/bash
# swc — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='swc-project'
readonly upstream_repo='swc'
readonly -a libcs=(gnu musl)

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly build_root="/build/${upstream_repo}-${version}"

# 版本数值（nightly 后缀先去掉）：v1.15 起 workspace 布局变化，
# 之前 binding crate 在 bindings/ 子目录
version_core="${version%%-*}"
IFS=. read -r major_ver minor_ver patch_ver <<< "${version_core#v}"
ver_num=$(( 10#${major_ver} * 1000000 + 10#${minor_ver} * 1000 + 10#${patch_ver} ))

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}"

# 准备：克隆上游（版本号 = 上游 tag 原样）
rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"

if [ ${ver_num} -lt 1015000 ]; then
    build_base="${build_root}/bindings"
else
    build_base="${build_root}"
fi

# 编译：gnu + musl 双 libc 循环构建 + 收集产物（命名与旧舰队一致）
cd "${build_base}"
# 上游 rust-toolchain.toml 若锁定工具链，target std 按锁定工具链安装
# （tailwindcss 教训：合并镜像后 musl 交叉 target 缺 std 报 E0463）
rustup target add loongarch64-unknown-linux-gnu loongarch64-unknown-linux-musl
for libc in "${libcs[@]}"; do
    target="loongarch64-unknown-linux-${libc}"
    extra_env=()
    if [ "${libc}" = musl ]; then
        extra_env=(CC_loongarch64_unknown_linux_musl=musl-gcc)
    fi
    env RUSTFLAGS="-C target-feature=+lsx,+lasx -C target-feature=-crt-static" \
        "${extra_env[@]}" \
        cargo build --release --target "${target}" -p binding_core_node
    cp "target/${target}/release/libbinding_core_node.so" \
        "${package_root}/libbinding_core_node_${libc}.so"
done

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
