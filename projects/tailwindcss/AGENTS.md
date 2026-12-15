# tailwindcss

Tailwind CSS 引擎 tailwind-oxide（Rust cdylib）的 LoongArch64 原生构建，
产出 `libtailwind_oxide_{gnu,musl}.so`。源自旧舰队仓库
loongarch64-releases/tailwindcss 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/tailwindlabs/tailwindcss（tag 格式：v 前缀，
  如 v4.3.5）
- 本地调整：`patches/patch.sh`（为 crates/oxide 加 cdylib crate-type）；
  RUSTFLAGS 开 `+lsx,+lasx`（与旧舰队一致）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

单镜像双 libc：旧舰队 gnu/musl 两个构建镜像（forky-slim / alpine）合并为
一个 rust:1.97.0-forky-slim 镜像；musl 交叉编译用 `musl-gcc` 链接、
`-crt-static`（cdylib 语义，同 swc 的 node binding 处理）。一次构建循环
产出两个 .so。

上游 `rust-toolchain.toml` 锁定工具链版本（构建时 rustup 自动下载，耗时
较长）；target std 由 process_version.sh 在源码树内按锁定工具链
`rustup target add` 安装（旧舰队 musl 版靠 alpine 原生 host std，
合并镜像后必须显式补，否则 musl 构建报 E0463 can't find crate for core）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/tailwindcss --yes 后重新触发。
