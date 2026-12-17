#!/bin/bash
set -euo pipefail

UPSTREAM_OWNER=MariaDB
UPSTREAM_REPO=server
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
    # 版本两种形态兼容：契约传 tag 原样（mariadb-X.Y.Z）或裸版本（X.Y.Z）
    local deb_ver="${VERSION#mariadb-}"
    git clone -b "mariadb-${deb_ver}" --depth 1 "https://github.com/${UPSTREAM_OWNER}/${UPSTREAM_REPO}.git" "${SRCS}/${VERSION}"
    pushd "${SRCS}/${VERSION}"
    mv debian/changelog debian/changelog.bak
    export DEBEMAIL="developers@lists.mariadb.org"
    export DEBFULLNAME="MariaDB Developers"   
    dch --create --package mariadb -v "1:${deb_ver}" -D sid "Initial Release"
    popd

    echo "✅ [Prepare] Environment ready."
}

# 2. 编译阶段：核心构建命令
build()
{
    echo "🔨 [Build] Compiling source code..."
    
    pushd "${SRCS}/${VERSION}"
    ./debian/autobake-deb.sh
    popd

    echo "✅ [Build] Compilation finished."
}

# 3. 后处理阶段：整理产物、清理临时文件、验证版本
post_build()
{
    echo "📦 [Post-Build] Organizing artifacts..."
    
    pushd "${SRCS}"
    mkdir -p /tmp/mariadb_deb
    cp mariadb-server_*.deb \
       mariadb-server-core_*.deb \
       mariadb-client_*.deb \
       mariadb-client-core_*.deb \
       mariadb-common_*.deb \
       mysql-common_*.deb \
       mariadb-backup_*.deb \
       libmariadb3_*.deb   \
       libmariadbd19_*.deb /tmp/mariadb_deb
    tar -czf "${DISTS}/${VERSION}/mariadb_deb.tar.gz" -C /tmp ./mariadb_deb
    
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
