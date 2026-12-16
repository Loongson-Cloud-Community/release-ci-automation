# swc

swc（Rust JavaScript/TypeScript 编译器）的 node binding
（libbinding_core_node）LoongArch64 原生构建，产出
`libbinding_core_node_{gnu,musl}.so`。源自旧舰队仓库
loongarch64-releases/swc 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/swc-project/swc（tag 格式：v 前缀，如 v1.16.22，
  另有 nightly tag 亦为正式 release 形态，releases/latest 语义与旧舰队一致）
- 本地调整：无补丁；RUSTFLAGS 开 `+lsx,+lasx -crt-static`（cdylib 动态
  链接语义，与旧舰队一致）；v1.15 起 binding crate 在仓库根（此前在
  `bindings/` 子目录），按版本数值分支（沿袭旧舰队）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

单镜像双 libc：旧舰队 gnu/musl 两个构建镜像（forky-slim / alpine3.24 +
clang22）合并为 rust:1.98.0-forky-slim + clang/llvm-dev（bindgen 依赖
libclang）+ musl-tools；musl 交叉编译用 `musl-gcc`。上游若以
rust-toolchain.toml 锁定工具链，target std 由 process_version.sh 在源码树内
`rustup target add` 安装（tailwindcss 同款处理）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/swc --yes 后重新触发。
