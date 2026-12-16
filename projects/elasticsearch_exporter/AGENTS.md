# elasticsearch_exporter

Prometheus elasticsearch_exporter 的 LoongArch64 原生构建。源自旧舰队仓库 loongarch64-releases/elasticsearch_exporter 的流水线迁移
（旧舰队「新布局」：process_version.sh 自包含，直接收编）。

## 与上游的派生关系

- 上游：https://github.com/prometheus-community/elasticsearch_exporter（tag 格式：v 前缀，去 v 提取（tag_regex））
- 本地调整：promu 预装（见「特殊逻辑」）
- 版本检测：github_releases（releases/latest）

## 特殊逻辑

- 收编时唯一契约改动：产物目录由 `dists/{proj}-{version}` 对齐为
  `dists/{version}`（build.py 收集约定），产物文件命名不变
- 多版本批量（versions.sh/batch_build.sh，若在）保留为手动工具；流水线
  为单版本：cron 构建最新，workflow_dispatch 可指定版本

- promu 预装（2026-12-16 收编修复）：prometheus 系 Makefile.bootstrap 从
  GitHub 拉 promu 发行包（loong64 资产缺失/旧载体资产已删时表现为
  `gzip: stdin: not in gzip format`）；镜像内 `go install
  github.com/prometheus/promu@v0.21.0` 预装到 /root/go/bin/promu 规避
  （node_exporter 原引用 loongarch64-releases/promu 旧载体 0.18.1 资产，
  随旧仓库删除失效，一并改为 go install）

## 重测发布

gh release delete {tag} --repo loongarch64-releases/elasticsearch_exporter --yes 后重新触发。
