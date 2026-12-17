#!/bin/bash
set -euo pipefail

SRC="${1}"
DEP_SRC_BASE="${CARGO_HOME}/registry/src"
DEST_DIR="${SRC}/third_party"

mkdir -p "${DEST_DIR}"

echo "patching..."

# 找到需要处理的 nix（< 0.27.0）
get_nix_src_and_patch()
{
    find "$DEP_SRC_BASE" -maxdepth 2 -type d -name "nix-*" | while read -r FULL_PATH; do
        # 最后一级目录名
        BASE_NAME=${FULL_PATH##*/}

        # 获取版本号，转为十进制
        NIX_VER=${BASE_NAME#nix-}
        IFS=. read -r major_ver minor_ver patch_ver <<< "$NIX_VER"
        VER_NUM=$(( 10#${major_ver} * 1000000 + 10#${minor_ver} * 1000 + 10#${patch_ver} ))

        # 打补丁
        if [ "$VER_NUM" -lt 27000 ]; then
             echo "patching ${BASE_NAME}"
             cp -a "$FULL_PATH" "$DEST_DIR"
	     patch_src "${BASE_NAME}" "${VER_NUM}"
        fi
    done
}

patch_src()
{
    local NIX_BASE_NAME="${1}"
    local NIX_VER_NUM="${2}"
    local PATHED_NIX_SRC="${DEST_DIR}/${NIX_BASE_NAME}"

    sed -i '/target_arch = "aarch64"/a\
target_arch = "loongarch64",' "${PATHED_NIX_SRC}/src/sys/ioctl/linux.rs"

    if grep -Fq "[patch.crates-io]" "${SRC}/Cargo.toml"; then
	sed -i "/\[patch.crates-io\]/a\
\"nix-${NIX_VER_NUM}\" = { package = \"nix\", path = \"${PATHED_NIX_SRC}\" }" "${SRC}/Cargo.toml"
    else
        cat << EOF >> "${SRC}/Cargo.toml"
[patch.crates-io]
"nix-${NIX_VER_NUM}" = { package = "nix", path = "${PATHED_NIX_SRC}" }
EOF
    fi
}

get_nix_src_and_patch

echo "done"
