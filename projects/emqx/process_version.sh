#!/bin/bash
set -euo pipefail
set -x

UPSTREAM_OWNER=emqx
UPSTREAM_REPO=emqx
VERSION="${1}"
# EL_VERSION（Erlang/OTP 大版本）旧 workflow 由第二参数传入；契约只传 $1，
# 默认 28（与 Dockerfile ARG 默认一致）
EL_VERSION="${2:-28}"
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
    
    git clone -b ${VERSION} --depth 1 "https://github.com/${UPSTREAM_OWNER}/${UPSTREAM_REPO}.git" "${SRCS}/${VERSION}"   

    echo "✅ [Prepare] Environment ready."
}

# 2. 编译阶段：核心构建命令
build()
{
    CLEAR_VER=${VERSION#v} && CLEAR_VER=${CLEAR_VER#e}
    MAJOR_VER=$(echo "$CLEAR_VER" | cut -d. -f1)
	
    echo "🔨 [Build] Compiling source code..."
    export CC="cc -fPIC -mcmodel=medium  -fpermissive -w -std=gnu99"
    export CXX="c++ -fPIC -mcmodel=medium  -fpermissive -w -std=gnu99"
    
    pushd "${SRCS}/${VERSION}"

    if [ "${EL_VERSION}" -le 26 ]; then
	EMQX_GOAL=emqx
    else
	EMQX_GOAL=emqx-enterprise
    fi

    if [ "${MAJOR_VER}" -lt 6 ]; then
	DEP_GOAL="deps-${EMQX_GOAL}"
    else
	DEP_GOAL=mix-deps-get
    fi

    # 获取依赖（重试：直连 repo.hex.pm 注册表偶发 key_list_unavailable，瞬断类）
    for _try in 1 2 3 4 5; do
        make "${DEP_GOAL}" && break
        echo "deps 获取失败（第 ${_try} 次），120s 后重试..."
        sleep 120
    done
    # 依赖打补丁
    "${PATCHES}/patch.sh" "${SRCS}/${VERSION}" "${VERSION}"
    # 构建
    make "${EMQX_GOAL}"
    # 打包
    make "${EMQX_GOAL}-tgz"
    make "${EMQX_GOAL}-pkg"
	
    popd

    echo "✅ [Build] Compilation finished."
}

# 3. 后处理阶段：整理产物、清理临时文件、验证版本
post_build()
{
    echo "📦 [Post-Build] Organizing artifacts..."
    if [ "${EL_VERSION}" -le 26 ]; then
	PKG_DIR="${SRCS}/${VERSION}/_packages/emqx"
    else
	PKG_DIR="${SRCS}/${VERSION}/_packages/emqx-enterprise"
    fi
    cp "${PKG_DIR}/"emqx* "${DISTS}/${VERSION}"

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
