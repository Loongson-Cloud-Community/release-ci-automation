# minijinja

Rust 模板引擎 minijinja 及其 CLI 的 LoongArch64 原生构建，
产出 `minijinja-cli-loongarch64-unknown-linux-gnu.tar.gz`。
源自旧舰队仓库 loongarch64-releases/minijinja 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/mitsuhiko/minijinja（tag 格式：裸版本号，如 2.24.0）
- 本地调整：无补丁；打包方式与旧舰队一致（CLI + CHANGELOG/README/LICENSE
  打成 tar.gz，目录名 `minijinja-cli-loongarch64-unknown-linux-gnu`）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

无。单 crate 构建（`cargo build --release --locked -p minijinja-cli`）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/minijinja --yes 后重新触发。
