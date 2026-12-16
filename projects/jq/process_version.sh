#!/bin/bash
set -euo pipefail

UPSTREAM_OWNER=jqlang
UPSTREAM_REPO=jq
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

# ======================================================================

PATCHES="${ROOT_DIR}/patches"
BUILD_DIR="${SRCS}/${VERSION}"
DIST_DIR="${DISTS}/${VERSION}"

# ==========================================
# 👇 用户自定义构建逻辑 (示例)
# ==========================================

echo "🔧 Compiling ${UPSTREAM_OWNER}/${UPSTREAM_REPO} ${VERSION}..."

# 1. 准备阶段：安装依赖、下载代码、应用补丁等
prepare()
{
    echo "📦 [Prepare] Setting up build environment..."
    
    rm -rf ${SRCS}/${VERSION}
    git clone -b ${VERSION} --depth=1 https://github.com/jqlang/jq ${SRCS}/${VERSION}
    
    echo "✅ [Prepare] Environment ready."
}

# 2. 编译阶段：核心构建命令
build()
{
    echo "🔨 [Build] Compiling source code..."
    (
        cd ${BUILD_DIR}
        mkdir -p /opt/jq
        git submodule update --init --recursive
        cp ${ROOT_DIR}/config.guess vendor/oniguruma/config.guess
        cp ${ROOT_DIR}/config.sub vendor/oniguruma/config.sub
        autoreconf -i
        ./configure \
            --disable-docs \
            --with-oniguruma=builtin \
            --enable-static \
            --enable-all-static \
            --prefix=/opt/jq
        make -j$(nproc)
        make install-strip
    ) 

    echo "✅ [Build] Compilation finished."
}

# 3. 后处理阶段：整理产物、清理临时文件、验证版本
post_build()
{
    echo "📦 [Post-Build] Organizing artifacts..."
    
    # TODO: 在此处添加整理命令
    cp -a /opt/jq/bin/jq $DIST_DIR/
    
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
