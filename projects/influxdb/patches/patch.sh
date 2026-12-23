#!/bin/bash
# 严格模式：修复记录 2026-12-17——原脚本无 set -e，wget 缺失等错误静默级联
set -euo pipefail

SRC="$1"
CLEAN_VERSION="${2#v}"
PATCHES="$3"
MAJOR_VER=$(echo "${CLEAN_VERSION}" | cut -d. -f1)
MINOR_VER=$(echo "${CLEAN_VERSION}" | cut -d. -f2)
PATCH_VER=$(echo "${CLEAN_VERSION}" | cut -d. -f3)
VER_NUM=$(( 10#$MAJOR_VER * 1000000 + 10#$MINOR_VER * 1000 + 10#$PATCH_VER ))

# 网络瞬断重试（2026-12-23 踩坑：proxy.golang.org TLS `bad record MAC` 瞬断，
# go get 一次失败即中断 prepare）——3 次重试，同 mix-deps-get 惯例
retry()
{
    local n=1
    until "$@"; do
        if [ "${n}" -ge 3 ]; then
            echo "❌ command failed after ${n} attempts: $*" >&2
            return 1
        fi
        echo "⚠️ attempt ${n} failed, retrying: $*" >&2
        n=$((n+1))
        sleep 5
    done
}

patch()
{
    echo "patching..."
    # influxdb v3
    if [ "${MAJOR_VER}" == 3 ]; then
        local PBS_VERSION=3.13.14
        local PBS_DATE=20260610
        local PBS_TARGET=loongarch64-unknown-linux-gnu

        # 下载并展开 CPython（直接实现，绕过上游 fetch-python-standalone.bash：
        # 该脚本按相对路径设计（${tmp}/$1），绝对路径调用会把产物留在临时
        # 目录，pyo3_config_file.txt 找不到——2026-12-17 踩坑记录）
        local PBS_CDN="https://github.com/Loongson-Cloud-Community/python-build-standalone/releases/download/${PBS_DATE}"
        local PBS_BINARY="cpython-${PBS_VERSION}+${PBS_DATE}-${PBS_TARGET}"
        local PBS_OUT="${SRC}/python-artifacts/${PBS_TARGET}"
        mkdir -p "${PBS_OUT}"
        curl -fsSL -o /tmp/pbs-runtime.tar.gz "${PBS_CDN}/${PBS_BINARY}-install_only_stripped.tar.gz"
        tar -C "${PBS_OUT}" -zxf /tmp/pbs-runtime.tar.gz
        # stripped 包缺 libpythonX.Y.so 开发链接名，pyo3 最终链接 -lpython3.13
        # 需要（cannot find -lpython3.13 教训）
        if ! ls "${PBS_OUT}"/python/lib/libpython"${PBS_VERSION%.*}".so >/dev/null 2>&1; then
            ln -sf "$(basename "$(ls "${PBS_OUT}"/python/lib/libpython*.so.* | head -1)")" \
                "${PBS_OUT}/python/lib/libpython${PBS_VERSION%.*}.so"
        fi
        # full 包只取许可信息（与上游 fetch 脚本同款裁剪）
        curl -fsSL -o /tmp/pbs-full.tar.zst "${PBS_CDN}/${PBS_BINARY}-debug-full.tar.zst"
        tar -C "${PBS_OUT}" --zstd -xf /tmp/pbs-full.tar.zst python/PYTHON.json python/licenses
        mv "${PBS_OUT}/python/PYTHON.json" "${PBS_OUT}/python/licenses"
        rm -f /tmp/pbs-runtime.tar.gz /tmp/pbs-full.tar.zst

        # pyo3 配置（与上游 fetch 脚本生成格式一致，路径直指实际位置）
        cat > "${PBS_OUT}/pyo3_config_file.txt" <<EOM
implementation=CPython
version=${PBS_VERSION%.*}
shared=true
abi3=false
lib_name=python${PBS_VERSION%.*}
lib_dir=${PBS_OUT}/python/lib
executable=${PBS_OUT}/python/bin/python${PBS_VERSION%.*}
pointer_width=64
build_flags=
suppress_build_script_link_lines=false
EOM
        cat "${PBS_OUT}/pyo3_config_file.txt"

        cat > "${PBS_OUT}/python/LICENSE.md" <<EOM
This version of InfluxDB is built against and uses the redistributable build of
'python-build-standalone' downloaded from:
  ${PBS_CDN}/${PBS_BINARY}-install_only_stripped.tar.gz
EOM

        if [ "${VER_NUM}" -ge 3009000 ]; then
	    # 裁剪 iox_query_udf (依赖 wasmtime)
	    "${PATCHES}/crop_iox_query_udf.sh" "${SRC}" "${VER_NUM}"
        fi

    # influxdb v1 v2
    elif [ "${MAJOR_VER}" -lt 3 ]; then
        pushd "${SRC}"
        if [ "${MAJOR_VER}" -eq 2 ]; then
            if [ "${MINOR_VER}" -lt 2 ]; then
                echo "Not adapted yet, bolt (Archived) not supported loongarch"
            else
                retry go get go.etcd.io/bbolt@v1.3.12
            fi
        elif [ "${VER_NUM}" -lt 1012000 ]; then
            retry go get golang.org/x/sys@v0.28.0
        fi
        retry go mod tidy

        if [ "${VER_NUM}" -le 2008000 ]; then
            mkdir -p "${SRC}/third_party"

            # 处理 flux 低版本带来的问题
            local flux_src=$(find /go/pkg/mod/github.com/influxdata/ -name flux@* | head -n 1)
            cp -a "${flux_src}" "${SRC}/third_party/flux"
            chmod -R u+w "${SRC}/third_party/flux"
            sed -i 's/channel =.*/channel = "stable"/' "${SRC}/third_party/flux/rust-toolchain.toml"
            pushd "${SRC}/third_party/flux/libflux"
            cargo update -p libc --precise 0.2.177
            if [[ ( "${MAJOR_VER}" -eq 2 && "${MINOR_VER}" -le 2 ) || "${VER_NUM}" -lt 1010000 ]]; then
                cargo update -p once_cell
                cargo update -p wasm-bindgen --precise 0.2.88
            fi
            popd

            go mod edit -replace github.com/influxdata/flux="${SRC}/third_party/flux"

            if [ "${MAJOR_VER}" -eq 2 ] && [ "${VER_NUM}" -le 2007006 ]; then
                # 处理 gosnowflake_src 低版本带来的问题
                local gosnowflake_src=$(find /go/pkg/mod/github.com/influxdata/ -name gosnowflake@* | sed -n '1p')
                cp -a "${gosnowflake_src}" "${SRC}/third_party/gosnowflake"
                chmod -R u+w "${SRC}/third_party/gosnowflake"
                sed -i 's/panic("failed to parse CA certificate.")/continue/g' third_party/gosnowflake/ocsp.go

                go mod edit -replace github.com/influxdata/gosnowflake="${SRC}/third_party/gosnowflake"
            fi
        fi
        retry go mod tidy
        popd
    fi

    echo "done"
}

patch
