#!/bin/bash

set -ex;

org='cli'
proj='cli'
version_num=20

versions() {
    curl -s https://api.github.com/repos/${org}/${proj}/releases | \
        jq -r ".[].tag_name" | \
        head -n $version_num | \
        sed -r 's:v::g'
}

build() {
    local version=$1
    ./build_on_host.sh $version
}

batch_build() {
    local versions_=$(versions)

    for version_ in $versions_; do
        build $version_
    done
}

upload () {
    local version=$1
    gh release create ${version} \
        --title "Release ${vesion}" \
        --notes "Automated build for version ${version} based on ${org}/${proj}" \
        dists/${proj}-${version}/*
}

batch_upload() { 
    local versions_=$(versions)

    for version_ in $versions_; do
        gh release view ${version_} > /dev/null 2>&1 || upload $version_
    done
}

batch_upload
