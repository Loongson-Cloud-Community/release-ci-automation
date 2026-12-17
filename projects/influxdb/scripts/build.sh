#!/bin/bash
set -euo pipefail

UPSTREAM_OWNER=influxdata
UPSTREAM_REPO=influxdb
VERSION="${1}"
echo "   🏢 Org:   ${UPSTREAM_OWNER}"
echo "   📦 Proj:  ${UPSTREAM_REPO}"
echo "   🏷️  Ver:   ${VERSION}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "${SCRIPT_DIR}")"
DISTS="${ROOT_DIR}/dists"
SRCS="${ROOT_DIR}/srcs"
PATCHES="${ROOT_DIR}/patches"

MAJOR_VER=$(echo ${VERSION#v} | cut -d. -f1)

mkdir -p "${DISTS}/${VERSION}" "${SRCS}"

# ==========================================
# 👇 用户自定义构建逻辑 (示例)
# ==========================================

echo "🔧 Compiling ${UPSTREAM_OWNER}/${UPSTREAM_REPO} ${VERSION}..."

# 1. 准备阶段：安装依赖、下载代码、应用补丁等
prepare()
{
    echo "📦 [Prepare] Setting up build environment..."

    # entry 模式下项目目录持久化：失败残留的源码目录会挡下次克隆，先清
    [ -d "${SRCS}/${VERSION}" ] && rm -rf "${SRCS}/${VERSION}"
    git clone -b "${VERSION}" --depth 1 "https://github.com/${UPSTREAM_OWNER}/${UPSTREAM_REPO}.git" "${SRCS}/${VERSION}"

    "${PATCHES}/patch.sh" "${SRCS}/${VERSION}" "${VERSION}" "${PATCHES}"

    echo "✅ [Prepare] Environment ready."
}

# 2. 编译阶段：核心构建命令
build()
{
    echo "🔨 [Build] Compiling source code..."
    
    pushd "${SRCS}/${VERSION}"

    # influxdb3
    if [ "${MAJOR_VER}" == 3 ]; then
        export PBS_TARGET=loongarch64-unknown-linux-gnu
        export PYO3_CONFIG_FILE="$(pwd)/python-artifacts/${PBS_TARGET}/pyo3_config_file.txt"
        export CARGO_INCREMENTAL=yes
        export CARGO_NET_GIT_FETCH_WITH_CLI=true
        local PROFILE=quick-release

        rustup toolchain install

        # profile=release 异常耗时，故使用 quick-release
        cargo build \
            --package="influxdb3" \
            --profile="${PROFILE}" \
            --no-default-features \
            --features="aws,gcp,azure,jemalloc_replacing_malloc"
    # influxdb2
    elif [ "${MAJOR_VER}" == 2 ]; then
        export COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
        export BUILD_DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        export RUSTLIB="$(rustc --print target-libdir)"
        export CGO_ENABLED=1
        export GO111MODULE=on
        export CC="${CC:-gcc}"
        export RUSTFLAGS="--cap-lints warn"
        export CGO_CFLAGS="-D_LARGEFILE64_SOURCE"
        export PKG_CONFIG="${SRCS}/${VERSION}/scripts/pkg-config.sh"

        # 生成 web 资源
        make generate-web-assets

        mkdir -p "${SRCS}/${VERSION}/bin/linux/loong64"
        go build \
            -tags 'assets,sqlite_foreign_keys,sqlite_json,static_build,noasm' \
            -buildmode=pie \
            -ldflags "-s -w -X main.version=${VERSION} -X main.commit=${COMMIT} -X main.date=${BUILD_DATE} -linkmode=external -extld=${CC} -extldflags '-fno-PIC -static-pie -Wl,-z,stack-size=8388608 -L${RUSTLIB} -L/usr/lib -Wl,-lunwind -Wl,-llzma'" \
            -o "${SRCS}/${VERSION}/bin/linux/loong64/influxd" \
            "${SRCS}/${VERSION}/cmd/influxd"
    # influxdb1
    elif [ "${MAJOR_VER}" == 1 ]; then
        export COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
        export CGO_ENABLED=1
        export GO111MODULE=on
        export RUSTFLAGS="--cap-lints warn"
        export PKG_CONFIG="${SRCS}/${VERSION}/pkg-config.sh"

        mkdir -p bin/linux/loong64
        for cmd in influx influx_inspect influxd; do
            go build \
              -tags 'netgo,osusergo' \
              -ldflags "-s -w -extldflags '-static' -X main.version=${VERSION} -X main.branch=${VERSION} -X main.commit=${COMMIT}" \
              -o "bin/linux/loong64/${cmd}" \
              "github.com/influxdata/influxdb/cmd/${cmd}"
        done 

    fi

    popd
    echo "✅ [Build] Compilation finished."
}

# 3. 后处理阶段：整理产物、清理临时文件、验证版本
post_build()
{
    echo "📦 [Post-Build] Organizing artifacts..."

    local MAJOR_VER=$(echo ${VERSION#v} | cut -d. -f1)

    # influxdb3
    if [ "${MAJOR_VER}" == 3 ]; then
        local PRODUCT="${DISTS}/${VERSION}/influxdb3-core-${VERSION}_linux_loongarch64.tar.gz"
        local EVERYTHING="/tmp/influxdb3-core-${VERSION}"
        local PROFILE="quick-release"
        mkdir -p "${EVERYTHING}"

        objcopy --compress-debug-sections "${SRCS}/${VERSION}/target/${PROFILE}/influxdb3"
        cp "${SRCS}/${VERSION}/target/${PROFILE}/influxdb3" "${EVERYTHING}/influxdb3"
        patchelf --set-rpath '$ORIGIN/python/lib:$ORIGIN/../lib/influxdb3/python/lib' "${EVERYTHING}/influxdb3"
        cp -a "${SRCS}/${VERSION}/python-artifacts/${PBS_TARGET}/python" "${EVERYTHING}/python"

        cp "${SRCS}/${VERSION}/LICENSE-APACHE" "${EVERYTHING}"
        cp "${SRCS}/${VERSION}/./LICENSE-MIT" "${EVERYTHING}"
        tar -czf "${PRODUCT}" -C /tmp "influxdb3-core-${VERSION}"
    # influxdb2
    elif [ "${MAJOR_VER}" == 2 ]; then
        local PRODUCT="${DISTS}/${VERSION}/influxd"
        local BUILD_OUTPUT="${SRCS}/${VERSION}/bin/linux/loong64/influxd"

        cp "${BUILD_OUTPUT}" "${PRODUCT}"
    # influxdb1
    elif [ "${MAJOR_VER}" == 1 ]; then
        local PRODUCT="${DISTS}/${VERSION}/influxdb-bins.tar.gz"
        local BUILD_OUTPUTS="${SRCS}/${VERSION}/bin/linux/loong64"
	
        tar -czf "${PRODUCT}" -C "${BUILD_OUTPUTS}" .
    fi

    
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

# ==========================================
# 👆 自定义逻辑结束
# ==========================================

cat > "${DISTS}/${VERSION}/release.txt" <<EOF
Project: ${UPSTREAM_REPO}
Organization: ${UPSTREAM_OWNER}
Version: ${VERSION}
Build Time: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF

echo "✅ Compilation finished."
ls -lh "${DISTS}/${VERSION}"
