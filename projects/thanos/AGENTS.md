# thanos

Thanos（Prometheus 长期存储/高可用）的 LoongArch64 原生构建，
产出 `thanos-<version>.linux-loong64.tar.gz`。源自旧舰队仓库
loongarch64-releases/thanos 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/thanos-io/thanos（tag 格式：v 前缀，如 v0.42.4）
- 本地调整：`patches/thanos-promu.patch`（promu 平台适配）；构建用
  `promu build` 而非 `make build`（后者 check-git 会在打补丁后失败）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致；
  releases/latest 不含 rc 预发布）

## 特殊逻辑

构建镜像预装 loong64 版 promu 0.20.0（官方 promu 无 linux-loong64 发布，
取自 loongarch64-releases/promu）。产物仅保留 tar.gz（裸二进制删除）。
构建镜像 Go ≥1.27（go.mod 要求 ≥1.26.10，golang:1.26 镜像自带 1.26.7
不满足；同 trivy 教训）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/thanos --yes 后重新触发。
