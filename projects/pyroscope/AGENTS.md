# pyroscope

Grafana Pyroscope（持续性能分析）的 LoongArch64 原生构建，产出
`pyroscope` + `profilecli` 双二进制。源自旧舰队仓库
loongarch64-releases/pyroscope 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/grafana/pyroscope（tag 格式：v 前缀，如 v2.4.3）
- 本地调整：`patches/patch.sh`（yarn install 后替换 UI 依赖中
  rolldown / lightningcss 的 loong64 native binding——按 yarn.lock 版本从
  loongarch64-releases/{rolldown,lightningcss} 下载）；构建 UI（yarn build）
  后 `IMAGE_TAG={version} make go/bin`，与旧舰队一致
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

构建镜像含 node v26.5.0（unofficial-builds loong64）+ corepack（yarn）+
Go ≥1.27（go.mod 工具链要求漂移教训，旧舰队 golang:1.26）。UI 构建依赖
yarn registry 网络（corepack 按上游 packageManager 字段取 yarn 版本）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/pyroscope --yes 后重新触发。
