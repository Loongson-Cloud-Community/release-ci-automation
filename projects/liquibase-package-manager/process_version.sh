#!/bin/bash
set -euo pipefail

UPSTREAM_OWNER=liquibase
UPSTREAM_REPO=liquibase-package-manager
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
    
    git clone -b "${VERSION}" --depth 1 "https://github.com/${UPSTREAM_OWNER}/${UPSTREAM_REPO}" "${SRCS}/${VERSION}"
    
    echo "✅ [Prepare] Environment ready."
}

# 2. 编译阶段：核心构建命令
build()
{
    echo "🔨 [Build] Compiling source code..."
    
    pushd "${SRCS}/${VERSION}"
    make updateVersion
    
    mkdir -p bin/linux_loong64
    CGO_ENABLED=0 GOOS=linux GOARCH=loong64 \
    go build -trimpath -ldflags="-s -w" \
        -o bin/linux_loong64/lpm \
        ./cmd/lpm/darwin.go
    
    popd

    echo "✅ [Build] Compilation finished."
}

# 3. 后处理阶段：整理产物、清理临时文件、验证版本
post_build()
{
    echo "📦 [Post-Build] Organizing artifacts..."
    
    local BUILD_OUTPUT="${SRCS}/${VERSION}/bin/linux_loong64/lpm"
    local PRODUCT="${DISTS}/${VERSION}/lpm-${VERSION#v}-linux-loong64.zip"

    zip -j "${PRODUCT}" "${BUILD_OUTPUT}"
    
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
