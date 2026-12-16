# elasticsearch

Elasticsearch 的 LoongArch64 发行包（gradle 源码构建），产出
`elasticsearch-<ver>-linux-loongarch64.tar.gz`。源自旧舰队仓库
loongarch64-releases/elasticsearch 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/elastic/elasticsearch（tag 格式：v 前缀，
  如 v9.6.0；既有 release 标签为裸版本，tag_regex 提取）
- 本地调整：`patches/` 五件套（与旧舰队一致）：loongnix maven 仓库注入、
  `linux-loongarch64-tar` 发行版目标注入（bundled_jdk.sh）、构建工具链适配
  （java_toolchain.sh）、多版本兼容（multi_version_patch.sh）、通用补丁
  （universal_patch.sh：libzstd、关依赖 SHA 校验、删 dockerx、**ML 组件取
  loongarch64-releases/ml-cpp 同版本 deps/nodeps 包**）
- 版本检测：github_releases + tag_regex

## 特殊逻辑

- 构建 JDK 按版本区间（<8.13 用 17，8.18–8.x 不支持，其余 21）；bundled
  JDK 取 version.properties（上限 26），均用镜像内 loongson JDK
  （ftp.loongnix.cn）+ openjdk-27（源码层编译）
- **当前暂停发布（2026-12-16）**：自动版本 v9.6.0 需要
  `ml-cpp-9.6.0-{deps,nodeps}.zip`，而 ml-cpp 构建止步 v9.5.6（败因
  sandboxed-api 依赖 libffi 的 CMake 在 loongarch64 失败，架构强相关缺
  资源）。流水线已用 v9.5.6 实测通过；等 ml-cpp 补上 9.6.0 包后：
  建载体仓库 + 建 workflow（cron 窗口散列）即可启用。故本项目暂无
  workflow 与载体仓库，旧仓库 loongarch64-releases/elasticsearch 保留未动
- wget 统一加 `--tries=5 --timeout=60 --retry-connrefused`（旧舰队网络
  下载失败教训）

## 重测发布

gh release delete {tag} --repo loongarch64-releases/elasticsearch --yes 后重新触发。
