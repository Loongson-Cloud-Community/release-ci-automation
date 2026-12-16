#!/bin/bash
# flink — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
set -euo pipefail

readonly version="$1"   # release-X.Y.Z 原样
readonly upstream_owner='apache'
readonly upstream_repo='flink'
readonly clean_ver="${version#release-}"

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly patches="${workspace}/patches"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly build_root="/build/${upstream_repo}-${version}"

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}"

# 准备：克隆上游（版本号 = 上游 tag 原样）+ 补丁
# （loongarch64 maven profile、log4j 排除、本地 npm、多版本 rollup 处理）
rm -rf "${build_root}"
git clone -b "${version}" --depth 1 \
    "https://github.com/${upstream_owner}/${upstream_repo}.git" "${build_root}"
"${patches}/patch.sh" "${build_root}" "${version}" "${patches}"

# 构建：mvn 直跑（镜像预装 maven，绕过 mvnw 发行包下载+SHA 校验失败点，
# 与旧舰队构建语义一致）。下载加固：.m2 持久化到挂载目录（重试不再全量
# 重下）+ wagon 重试（central 下载损坏 Tag mismatch 是已知失败点）
cd "${build_root}"
mvn clean package \
    -DskipTests \
    -Djdk17 \
    -Pjava17-target,loongarch64 \
    -U \
    -Dmaven.repo.local=/workspace/build/.m2 \
    -Dmaven.wagon.http.retryHandler.count=5

# 收集产物（NOTICE/licenses 拷入发行目录后打包）
build_outputs="${build_root}/flink-dist/target/flink-${clean_ver}-bin"
cp -r "${build_root}/NOTICE" "${build_root}/licenses" \
    "${build_outputs}/flink-${clean_ver}/"
tar -czf "${package_root}/flink-${clean_ver}-bin-scala_2.12.tgz" \
    -C "${build_outputs}" "flink-${clean_ver}"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
