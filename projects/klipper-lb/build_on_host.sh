#!/bin/bash

set -ex;

cd "$(dirname "${BASH_SOURCE[0]}")"

org='k3s-io'
proj='klipper-lb'

version=$1

docker_build() {
    if [[ -z ${version} ]]; then
        version=$(./versions.sh 1)
    fi
    declare -l builder
    builder="${org}-${proj}-builder"
    local version=${version#v}
    docker build -t ${builder} -f Dockerfile.build .
    docker run --rm -v/var/run/docker.sock:/var/run/docker.sock -v$(pwd):/workspace -e KLIPPER_LB_VERSION=${version} ${builder}
    docker rmi ${builder}
}

docker_build
