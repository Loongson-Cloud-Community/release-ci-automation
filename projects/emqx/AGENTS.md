# emqx

emqx/emqx 的 LoongArch64 原生构建。源自旧舰队仓库
loongarch64-releases/emqx 的流水线迁移（旧标准布局 scripts/build.sh →
process_version.sh 收编）。

## 与上游的派生关系

- 上游：https://github.com/emqx/emqx（构建形态：Erlang/OTP）
- 本地调整：patches/ 照搬
- 版本检测：github_releases（tag 原样）

## 特殊逻辑

- 收编适配：目录定义块改写（DISTS=/workspace/dists、SRCS=/build/srcs、
  PATCHES=/workspace/patches），丢弃 release.txt/chown（manifest.json 替代），
  构建逻辑（prepare/build/post_build）逐字保留
- EL_VERSION（Erlang/OTP 大版本）原由旧 workflow 第二参数传入，收编后
  默认 28（与 Dockerfile ARG 默认一致）

## 当前暂停发布（2026-12-17）

- 构建文件已迁入并验证到最后一步，卡在 **Hex 注册表网络**：mix deps.get
  需要 repo.hex.pm 的注册表（key lists / 包记录），而 repo.hex.pm 在构建
  网络完全不通（15s 超时）；hexpm.upyun.com 镜像可达但注册表逐文件缓存
  坏死（freshness_expired，多轮重试跨不过去）；builds.hex.pm 只托管
  installs 不代理注册表。
- workflow 已 disable（防止 nightly 空跑失败）。**启用条件**：网络放行
  repo.hex.pm 或提供可用 Hex 镜像后，`gh workflow enable release-emqx.yml`
  + 手动 dispatch 验证即可。
- 构建流程其余部分已验证（git 依赖拉取正常，Erlang 构建启动正常），
  仅 mix-deps-get 一步受阻；process_version.sh 已带 5×2min 重试跨缓存窗口。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/emqx --yes 后重新触发。
