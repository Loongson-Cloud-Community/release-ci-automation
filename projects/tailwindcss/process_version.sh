#!/bin/bash
# tailwindcss — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='tailwindlabs'
readonly upstream_repo='tailwindcss'
readonly -a libcs=(gnu musl)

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

# 准备：克隆上游（版本号 = 上游 tag 原样）+ 补丁（为 oxide 加 cdylib crate-type）
rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"
"${patches}/patch.sh" "${build_root}"

# 编译：gnu + musl 双 libc 循环构建 + 收集产物（命名与旧舰队一致）
cd "${build_root}"
# 上游 rust-toolchain.toml 锁定工具链版本（旧舰队 musl 版是 alpine 原生构建，
# host std 天然可用；合并镜像后须为锁定工具链补齐 target std）
rustup target add loongarch64-unknown-linux-gnu loongarch64-unknown-linux-musl
for libc in "${libcs[@]}"; do
    target="loongarch64-unknown-linux-${libc}"
    flags="-C target-feature=+lsx,+lasx"
    extra_env=()
    if [ "${libc}" = musl ]; then
        # musl 交叉编译：musl-gcc 链接，cdylib 不做全静态（swc 同款语义）
        flags="${flags} -C target-feature=-crt-static"
        extra_env=(CC_loongarch64_unknown_linux_musl=musl-gcc)
    fi
    env RUSTFLAGS="${flags}" "${extra_env[@]}" \
        cargo build --release --target "${target}" -p tailwind-oxide
    cp "target/${target}/release/libtailwind_oxide.so" \
        "${package_root}/libtailwind_oxide_${libc}.so"
done

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
