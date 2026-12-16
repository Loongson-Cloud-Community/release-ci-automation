FROM lcr.loongnix.cn/library/debian:unstable

RUN apt update && apt install -y git \
    make \
    libseccomp-dev \
    wget \
    cmake \
    g++ \
    zip \
    ninja-build \
    libssl-dev

    

ENV CMAKE_VERSION=''

CMD ["sh", "-c","/workspace/process_version.sh $CMAKE_VERSION"]
