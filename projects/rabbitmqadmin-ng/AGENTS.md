# rabbitmqadmin-ng

RabbitMQ 新版管理 CLI（Rust）的 LoongArch64 原生构建，产出 glibc 与 musl
双 target 的 `rabbitmqadmin-<ver>-loongarch64-unknown-linux-{gnu,musl}`。
源自旧舰队仓库 loongarch64-releases/rabbitmqadmin-ng 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/rabbitmq/rabbitmqadmin-ng（tag 格式：v 前缀，
  如 v2.35.0）
- 本地调整：无补丁；musl target 用 `musl-gcc` + `+crt-static`（静态链接，
  与旧舰队一致）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

单镜像双 target：构建镜像 rustup 装
`loongarch64-unknown-linux-{gnu,musl}` 两个 target，一次构建产出两个产物。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/rabbitmqadmin-ng --yes 后重新触发。
