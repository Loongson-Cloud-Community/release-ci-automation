#!/bin/bash
# rabbitmqadmin-ng — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='rabbitmq'
readonly upstream_repo='rabbitmqadmin-ng'
readonly -a targets=(
    'loongarch64-unknown-linux-gnu'
    'loongarch64-unknown-linux-musl'
)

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

# 编译：glibc + musl 双 target + 收集产物（命名与旧舰队一致）
cd "${build_root}"

# glibc
cargo build --release --target=loongarch64-unknown-linux-gnu

# musl
RUSTFLAGS="-C target-feature=+crt-static" \
CC_loongarch64_unknown_linux_musl=musl-gcc \
    cargo build --release --target=loongarch64-unknown-linux-musl

for target in "${targets[@]}"; do
    cp "target/${target}/release/rabbitmqadmin" \
        "${package_root}/rabbitmqadmin-${version#v}-${target}"
done

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
