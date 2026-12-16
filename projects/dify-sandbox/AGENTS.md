# dify-sandbox

langgenius/dify-sandbox 的 LoongArch64 原生构建。源自旧舰队仓库
loongarch64-releases/dify-sandbox 的流水线迁移（旧标准布局 scripts/build.sh →
process_version.sh 收编）。

## 与上游的派生关系

- 上游：https://github.com/langgenius/dify-sandbox（构建形态：Go（build/build_loong64.sh））
- 本地调整：patches/ 照搬
- 版本检测：github_releases（tag 原样）

## 特殊逻辑

- 收编适配：目录定义块改写（DISTS=/workspace/dists、SRCS=/build/srcs、
  PATCHES=/workspace/patches），丢弃 release.txt/chown（manifest.json 替代），
  构建逻辑（prepare/build/post_build）逐字保留
- 所有脚本保留旧舰队的函数式结构与产物命名
- Go 工具链 1.27（cadvisor 同款修法）：1.25 触发 loong64 链接器
  `unknown relocation type 110`（CGO 场景），升 1.27 解决

## 重测发布

gh release delete {tag} --repo loongarch64-releases/dify-sandbox --yes 后重新触发。
