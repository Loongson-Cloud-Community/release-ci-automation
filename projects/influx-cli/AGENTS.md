# influx-cli

InfluxDB CLI 的 LoongArch64 原生构建，产出 `influx` 二进制。源自旧舰队仓库
loongarch64-releases/influx-cli 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/influxdata/influx-cli（tag 格式：v 前缀，如 v2.8.0）
- 本地调整：无补丁；prepare 阶段 `go get go.etcd.io/bbolt@v1.3.12 && go mod
  tidy`（沿袭旧舰队）；v2.6 及更早用 `go build` 直出，其余用 `make`
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

无。构建镜像 Go 版本 ≥1.27（上游 go.mod 要求，官方 golang 镜像
GOTOOLCHAIN=local，须镜像自带新版 Go；旧舰队用 1.26 导致构建失败）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/influx-cli --yes 后重新触发。
