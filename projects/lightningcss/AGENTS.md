# lightningcss

parcel-bundler/lightningcss 的 node binding（liblightningcss_node）LoongArch64
原生构建，产出 `liblightningcss_node_{gnu,musl}.so`。源自旧舰队仓库
loongarch64-releases/lightningcss 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/parcel-bundler/lightningcss（tag：v 前缀，原样）
- 旧舰队为 gnu/musl 双 Dockerfile 分次构建；收编合并为**单镜像双 target**
  （swc/tailwindcss 同构），产物命名不变
- 版本检测：github_releases（tag 原样）

## 特殊逻辑

- musl 走 musl-gcc 交叉（CC_loongarch64_unknown_linux_musl）+ 源码树内
  rustup target add（上游 rust-toolchain.toml 锁定时按锁定安装）
- RUSTFLAGS `-C target-feature=+lsx,+lasx` 照搬旧舰队

## 重测发布

gh release delete {tag} --repo loongarch64-releases/lightningcss --yes 后重新触发。
