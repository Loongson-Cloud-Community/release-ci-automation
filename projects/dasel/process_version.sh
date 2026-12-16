#!/bin/bash
set -euo pipefail

UPSTREAM_OWNER=TomWright
UPSTREAM_REPO=dasel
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

echo "🔧 Compiling ${UPSTREAM_OWNER}/${UPSTREAM_REPO} ${VERSION}..."

# 1. 准备阶段：安装依赖、下载代码、应用补丁等
prepare()
{
    echo "📦 [Prepare] Setting up build environment..."
    
    git clone -b "${VERSION}" "https://github.com/${UPSTREAM_OWNER}/${UPSTREAM_REPO}.git" "${SRCS}/${VERSION}"
    
    echo "✅ [Prepare] Environment ready."
}

# 2. 编译阶段：核心构建命令
build()
{
    echo "🔨 [Build] Compiling source code..."
    
    pushd "${SRCS}/${VERSION}"
    local MODULE_PATH="$(go list -m -f '{{.Path}}')"
    mkdir -p bin/

    CGO_ENABLED=0 go build -o bin/dasel \
	   -ldflags="-w -s -X ${MODULE_PATH}/internal.Version=${VERSION}" \
	   ./cmd/dasel
    popd

    echo "✅ [Build] Compilation finished."
}

# 3. 后处理阶段：整理产物、清理临时文件、验证版本
post_build()
{
    echo "📦 [Post-Build] Organizing artifacts..."
    
    local PRODUCT="${DISTS}/${VERSION}/dasel_linux_loong64"
    cp "${SRCS}/${VERSION}/bin/dasel" "${PRODUCT}"
    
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
