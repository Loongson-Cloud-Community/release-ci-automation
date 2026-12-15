# cadvisor

Google cadvisor（容器资源监控）的 LoongArch64 原生构建，产出 `cadvisor`
二进制。源自旧舰队仓库 loongarch64-releases/cadvisor 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/google/cadvisor（tag 格式：v 前缀，如 v0.60.5）
- 本地调整：`patches/loongarch64.patch`（跳过 lint/boilerplate 检查、
  架构白名单加 loong64）；产物收集只取 `_output/` 顶层文件（平铺契约）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

无。`make`（all: presubmit build）构建单二进制。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/cadvisor --yes 后重新触发。
