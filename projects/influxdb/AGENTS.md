# influxdb

influxdata/influxdb 的 LoongArch64 原生构建。源自旧舰队仓库
loongarch64-releases/influxdb 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/influxdata/influxdb（tag：v 前缀，原样；
  旧历史含 v1.x/v3.x 双版本流，检测逻辑现等价 releases/latest）
- 本地调整：patches/ 照搬（v1/v2 的 go get / go mod tidy 加 3 次网络瞬断
  重试，proxy.golang.org TLS 瞬断见 docs/03 2026-12-23）
- 版本检测：github_releases（tag 原样）

## 特殊逻辑

- **非标准构建形态**（build.entry 覆写，同 docker/klipper-lb 模式）：
  构建环境随大版本切换（1.x/2.x = golang:alpine；3.x = debian + Rust），
  scripts/build_in_docker.sh 按 MAJOR_VER 选 Dockerfile-influxdb1n2 /
  Dockerfile-influxdb3，宿主机 docker 自管。旧 scripts/{build,patch}.sh
  随迁（entry 模式保留旧目录语义，ROOT_DIR=项目根 → dists/{version}
  契约自动满足）

## 重测发布

gh release delete {tag} --repo loongarch64-releases/influxdb --yes 后重新触发。
