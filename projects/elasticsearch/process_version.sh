#!/bin/bash
# elasticsearch — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
# gradle 源码构建（linux-loongarch64-tar 发行版由 patches 注入），
# bundled JDK 用镜像内 loongson JDK，ML 组件取 loongarch64-releases/ml-cpp 同版本包
set -euo pipefail

readonly version="$1"   # 裸版本号（如 9.5.6）
readonly upstream_owner='elastic'
readonly upstream_repo='elasticsearch'

major_ver=$(echo "$version" | cut -d. -f1)
minor_ver=$(echo "$version" | cut -d. -f2)
patch_ver=$(echo "$version" | cut -d. -f3)
ver_num=$(( 10#$major_ver * 1000000 + 10#$minor_ver * 1000 + 10#$patch_ver ))

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly patches="${workspace}/patches"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly src_root="/build/${upstream_repo}-${version}"

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}"

# 准备：源码 tarball（版本号 = 上游 tag 原样 + v）+ 补丁链
rm -rf "${src_root}"
mkdir -p "${src_root}"
wget -O "/build/${version}.tar.gz" --tries=5 --timeout=60 --retry-connrefused \
    "https://github.com/${upstream_owner}/${upstream_repo}/archive/refs/tags/v${version}.tar.gz"
tar -xzf "/build/${version}.tar.gz" -C "${src_root}" --strip-components=1

"${patches}/patch.sh" "${src_root}" "${version}" "${patches}"

# 构建时版本配置（JDK 17/21 按版本区间；与旧舰队一致）
if [ "${ver_num}" -lt 7017000 ]; then
    echo "The current version is not supported or has not been tested yet"
    exit 1
elif [ "${ver_num}" -lt 8013000 ]; then
    jdk_build=17
elif [ "${ver_num}" -ge 8018000 ] && [ "${ver_num}" -lt 9000000 ]; then
    echo "jdk 18/19/20 are required to handle preview features in current version"
    exit 1
else
    jdk_build=21
fi
export JAVA_HOME="/usr/lib/jvm/java-${jdk_build}-openjdk-loong64"
export PATH="${JAVA_HOME}/bin:${PATH}"

# 运行时 bundled JDK（server VM 目前最高到 26）
jdk_bundled=$(sed -n 's/^bundled_jdk *= *\([0-9]\+\).*/\1/p' \
    "${src_root}/build-tools-internal/version.properties")
if [ "${jdk_bundled}" -gt 26 ]; then
    jdk_bundled=26
fi
bundled_jdk_home="/usr/lib/jvm/java-${jdk_bundled}-openjdk-loong64"
export RUNTIME_JAVA_HOME="${bundled_jdk_home}"

# 构建（linux-loongarch64-tar 发行版由 patches 注入）
cd "${src_root}"
./gradlew distribution:archives:linux-loongarch64-tar:assemble \
          --warning-mode=none \
          -PloongarchBundledJdkHome="${bundled_jdk_home}" \
          -PloongarchBundledJdkMajor="${jdk_bundled}"

# 收集产物（与旧舰队一致）
build_out="${src_root}/distribution/archives/linux-loongarch64-tar/build/distributions/elasticsearch-${version}-SNAPSHOT-linux-loongarch64.tar.gz"
mv "${build_out}" "${package_root}/elasticsearch-${version}-linux-loongarch64.tar.gz"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
