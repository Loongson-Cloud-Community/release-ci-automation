#!/bin/bash
# kibana — 容器内自包含构建入口（约定：$1=版本号，产物输出到 /workspace/dists/{version}/）
# 重打包流程：官方 x86_64 发行包 → 换 loong64 node（unofficial-builds）→
# 替换原生模块 re2.node（若存在）→ 重打 tar
set -euo pipefail

readonly version="$1"   # 裸版本号（如 9.6.0）
readonly upstream_owner='elastic'
readonly upstream_repo='kibana'

# 映射目录（由 docker run -v $(项目目录):/workspace 挂载）
readonly workspace="/workspace"
readonly dists="${workspace}/dists"
readonly package_root="${dists}/${version}"
readonly src_root="/build"

echo "   🏢 Org:   ${upstream_owner}"
echo "   📦 Proj:  ${upstream_repo}"
echo "   🏷️  Ver:   ${version}"

echo "🔧 Compiling ${upstream_owner}/${upstream_repo} ${version}..."
mkdir -p "${package_root}" "${src_root}"
cd "${src_root}"

# 准备：克隆上游取 node 版本（版本 = 上游 tag 原样 + v）。
# node 版本声明随上游迁移过位置：老版本 .node-version，v9.6 为 .nvmrc /
# package.json engines.node，三级兼容读取
rm -rf "${src_root}/${upstream_repo}-${version}" "${src_root}/node"
git clone -b "v${version}" --depth=1 \
    "https://github.com/${upstream_owner}/${upstream_repo}" "${src_root}/kibana-src"
node_version=$(cat "${src_root}/kibana-src/.node-version" 2>/dev/null \
    || cat "${src_root}/kibana-src/.nvmrc" 2>/dev/null \
    || sed -n 's/.*"node": *"\([0-9][0-9.]*\)".*/\1/p' "${src_root}/kibana-src/package.json" | head -1)
node_version="${node_version#v}"
echo "***************** Node version is ${node_version}"
if [ -z "${node_version}" ]; then
    echo "Error: .node-version is empty or missing"
    exit 1
fi
rm -rf "${src_root}/kibana-src"

# 下载官方 x86_64 发行包 + loong64 node
wget --tries=5 --timeout=60 --retry-connrefused \
    "https://artifacts.elastic.co/downloads/${upstream_repo}/${upstream_repo}-${version}-linux-x86_64.tar.gz"
tar -xf "${upstream_repo}-${version}-linux-x86_64.tar.gz"
kibana_dir="${upstream_repo}-${version}"

wget --tries=5 --timeout=60 --retry-connrefused \
    "https://unofficial-builds.nodejs.org/download/release/v${node_version}/node-v${node_version}-linux-loong64.tar.gz"
tar -xf "node-v${node_version}-linux-loong64.tar.gz"
mv -v "./node-v${node_version}-linux-loong64" node

# 替换 x86_64 包中的 node 目录 + 修正启动脚本中的 node 路径
rm -rf "${kibana_dir}/node"
mv node "${kibana_dir}/"
sed -i 's|NODE="${DIR}/node/glibc-217/bin/node"|NODE="${DIR}/node/bin/node"|g' "${kibana_dir}/bin/kibana"
sed -i 's|NODE="${DIR}/node/default/bin/node"|NODE="${DIR}/node/bin/node"|g' "${kibana_dir}/bin/kibana"

# 原生模块替换：re2.node（高版本已不包含 re2.node，存在才替换）
re2_node=$(find "${kibana_dir}" -name "re2.node")
if [ -z "${re2_node}" ]; then
    echo "未找到 re2.node，跳过替换。"
else
    wget --tries=5 --timeout=60 --retry-connrefused \
        http://cloud.loongnix.cn/releases/loongarch64/node-re2/1.24.0/re2.node
    rm -rf ${re2_node}
    cp ./re2.node ${re2_node}
fi

# 生成 loongarch64 发行包（产物形态与旧舰队一致）
mv "${kibana_dir}" "${upstream_repo}-${version}-linux-loongarch64"
tar -zcf "${package_root}/${upstream_repo}-${version}-linux-loongarch64.tar.gz" \
    "${upstream_repo}-${version}-linux-loongarch64"

echo "✅ [Build] Artifacts ready in ${package_root}"
ls -l "${package_root}"
