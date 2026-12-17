#!/bin/bash
set -euo pipefail

UPSTREAM_OWNER=langgenius
UPSTREAM_REPO=dify-sandbox
VERSION="${1}"
echo "   🏢 Org:   ${UPSTREAM_OWNER}"
echo "   📦 Proj:  ${UPSTREAM_REPO}"
echo "   🏷️  Ver:   ${VERSION}"

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
SCRIPT_DIR="/workspace"
ROOT_DIR="/workspace"
DISTS="/workspace/dists"
SRCS="/build/srcs"
PATCHES="/workspace/patches"

mkdir -p "${DISTS}/${VERSION}" "${SRCS}"

# ==========================================
# 👇 用户自定义构建逻辑 (示例)
# ==========================================

echo "🔧 Compiling ${UPSTREAM_OWNER}/${UPSTREAM_REPO} ${VERSION}..."

# 1. 准备阶段：安装依赖、下载代码、应用补丁等
prepare()
{
    echo "📦 [Prepare] Setting up build environment..."
    
    [ -d "${SRCS}/${VERSION}" ] && rm -rf "${SRCS}/${VERSION}"
    mkdir -p "${SRCS}/${VERSION}"
    wget -O "${SRCS}/${VERSION}.tar.gz" --quiet --show-progress "https://github.com/${UPSTREAM_OWNER}/${UPSTREAM_REPO}/archive/refs/tags/${VERSION}.tar.gz"
    tar -xzf "${SRCS}/${VERSION}.tar.gz" -C "${SRCS}/${VERSION}" --strip-components=1

    cp "${PATCHES}/python-syscalls_loong64.go" "${SRCS}/${VERSION}/internal/static/python_syscall/syscalls_loong64.go"
    cp "${PATCHES}/nodejs-syscalls_loong64.go" "${SRCS}/${VERSION}/internal/static/nodejs_syscall/syscalls_loong64.go"
    cp "${PATCHES}/config_default_loong64.go" "${SRCS}/${VERSION}/internal/static/"
    cp "${PATCHES}/seccomp_syscall_loong64.go" "${SRCS}/${VERSION}/internal/core/lib/"

    cp "${SRCS}/${VERSION}/build/build_amd64.sh" "${SRCS}/${VERSION}/build/build_loong64.sh"
    sed -i 's/amd64/loong64/g' "${SRCS}/${VERSION}/build/build_loong64.sh"
    chmod +x "${SRCS}/${VERSION}/build/build_loong64.sh"

    echo "✅ [Prepare] Environment ready."
}

# 2. 编译阶段：核心构建命令
build()
{
    echo "🔨 [Build] Compiling source code..."
    
    pushd "${SRCS}/${VERSION}"
    go mod tidy
    ./build/build_loong64.sh
    popd

    echo "✅ [Build] Compilation finished."
}

# 3. 后处理阶段：整理产物、清理临时文件、验证版本
post_build()
{
    echo "📦 [Post-Build] Organizing artifacts..."
    
    cp "${SRCS}/${VERSION}/main" "${SRCS}/${VERSION}/env" "$DISTS/${VERSION}/"
    
    echo "✅ [Post-Build] Artifacts ready in ./dists/${VERSION}."
}

# 主入口
main()
{
    prepare
    build
    post_build
}

main
echo "✅ [Build] Artifacts ready in ${DISTS}/${VERSION}"
ls -l "${DISTS}/${VERSION}"
