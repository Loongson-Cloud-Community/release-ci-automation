# cri-tools

kubernetes-sigs/cri-tools 的 LoongArch64 原生构建。源自旧舰队仓库
loongarch64-releases/cri-tools 的流水线迁移（旧标准布局 scripts/build.sh →
process_version.sh 收编）。

## 与上游的派生关系

- 上游：https://github.com/kubernetes-sigs/cri-tools（构建形态：Go（make crictl））
- 本地调整：无
- 版本检测：github_releases（tag 原样）

## 特殊逻辑

- 收编适配：目录定义块改写（DISTS=/workspace/dists、SRCS=/build/srcs、
  PATCHES=/workspace/patches），丢弃 release.txt/chown（manifest.json 替代），
  构建逻辑（prepare/build/post_build）逐字保留
- 所有脚本保留旧舰队的函数式结构与产物命名

## 重测发布

gh release delete {tag} --repo loongarch64-releases/cri-tools --yes 后重新触发。
