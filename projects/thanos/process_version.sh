#!/bin/bash
# thanos — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"
readonly upstream_owner='thanos-io'
readonly upstream_repo='thanos'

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

# 准备：克隆上游（版本号 = 上游 tag 原样）
rm -rf "${build_root}"
git clone -b "${version}" --depth=1 \
    "https://github.com/${upstream_owner}/${upstream_repo}" "${build_root}"

# 编译 + 打包
# thanos 官方用 promu 构建，--prefix 直接指定二进制输出目录
# 注意：不要用 `make build`，其依赖 check-git（应用补丁后 worktree 变脏会失败）
# 和 deps（go mod tidy 弄脏 go.mod/go.sum）
cd "${build_root}"
shopt -s nullglob
local_patches=("${patches}"/*.patch)
shopt -u nullglob
if [ ${#local_patches[@]} -gt 0 ]; then
    git apply "${local_patches[@]}"
fi
promu build -v --prefix "${package_root}"
# promu tarball 从二进制目录打包，命名: thanos-<version>.<GOOS>-<GOARCH>.tar.gz
# （输出到源码树当前目录）
promu tarball "${package_root}"
# 最终只需 tar.gz：移入产物目录，删除裸二进制
mv "${build_root}"/thanos-*.tar.gz "${package_root}/"
rm -f "${package_root}/thanos"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
