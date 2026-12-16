# kibana

Elastic Kibana 的 LoongArch64 发行包（重打包），产出
`kibana-<ver>-linux-loongarch64.tar.gz`。源自旧舰队仓库
loongarch64-releases/kibana 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/elastic/kibana（tag 格式：v 前缀，如 v9.6.0；
  既有 release 标签为裸版本，tag_regex 提取）
- 流程：**重打包**（非源码构建）——下载官方 `linux-x86_64` 发行包，
  换 loong64 node（版本取上游声明，三级兼容读取：`.node-version` →
  `.nvmrc` → package.json `engines.node`——v9.6 起上游移除了
  .node-version；unofficial-builds 发行），修正 bin/kibana 的 node 路径，
  替换原生模块 re2.node（cloud.loongnix.cn 的 loong64 构建；高版本已不含
  re2.node，存在才替换）
- 版本检测：github_releases + tag_regex

## 特殊逻辑

- Dockerfile.build 清除旧仓库 CUDA/JETPACK 模板残留（重打包只需
  下载/解包工具）；wget 统一加 `--tries=5 --timeout=60 --retry-connrefused`
- 风险：新版 kibana 若新增其他原生 .node 模块（re2 之外），需按同款思路
  补 loong64 构建替换，否则运行期才暴露

## 重测发布

gh release delete {tag} --repo loongarch64-releases/kibana --yes 后重新触发。
