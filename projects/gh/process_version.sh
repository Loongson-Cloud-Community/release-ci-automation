#!/bin/bash
set -exuo pipefail

readonly version="$1"

readonly org='cli'
readonly proj='cli'
readonly arch='loongarch64'
readonly goarch='loong64'
readonly proj_name="${proj}-${version}"

# 映射目录
readonly workspace="/workspace"
readonly dists="${workspace}/dists"
readonly patches="${workspace}/patches"

readonly build="/build"
readonly source_root="${build}/${proj_name}"
readonly build_root="${build}/${proj_name}"
readonly package_root="${dists}/${version}"

mkdir -p "${build}"


apply_patches()
{
    for patch_ in ${patches}/*.patch;
    do
        git apply ${patch_}
    done
}

fetch_source_code()
{
    rm -rf "${source_root}"
    git clone --branch "v${version}" --depth=1 "https://github.com/${org}/${proj}" "${source_root}"
}

build(){
    pushd "${build_root}"
        rm -rf .goreleaser.yml
        cp /workspace/goreleaser.yml .goreleaser.yml
        goreleaser build --skip=validate --clean
        goreleaser release --clean --skip=validate --skip=publish --skip=sign
    popd
}

package(){
    rm -rf "${package_root}"
    mkdir -p "${package_root}"
    pushd "${package_root}"
        cp -a ${build_root}/dist/*.tar.gz ./
        cp -a ${build_root}/dist/*.deb ./
        cp -a ${build_root}/dist/*.rpm ./
    popd

}

main()
{
    fetch_source_code
    build
    package
}

main "$@"
