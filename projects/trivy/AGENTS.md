# trivy

Trivy（容器/镜像安全扫描）的 LoongArch64 原生构建，产出
`trivy_<ver>_Linux-loong64.{deb,rpm,tar.gz}`。源自旧舰队仓库
loongarch64-releases/trivy 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/aquasecurity/trivy（tag 格式：v 前缀，如 v0.74.0）
- 本地调整：`config/goreleaser.yml`（本地 goreleaser 配置，构建时拷入源码树
  覆盖使用；产出 loong64 deb/rpm/tar.gz）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

无。goreleaser 一键构建（`--skip=publish,docker,sign,validate`），
构建镜像内预装 goreleaser v2.18.0 loong64。构建镜像 Go ≥1.27
（v0.77.0 起 go.mod 要求 ≥1.27；旧舰队 golang:1.26.3 因此失败，
GOTOOLCHAIN=local 时镜像自带 Go 版本必须满足上游 go.mod）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/trivy --yes 后重新触发。
