# klipper-lb

k3s klipper-lb 负载均衡的 LoongArch64 原生构建。源自旧舰队仓库 loongarch64-releases/klipper-lb 的流水线迁移
（旧舰队「新布局」：process_version.sh 自包含，直接收编）。

## 与上游的派生关系

- 上游：https://github.com/k3s-io/klipper-lb（tag 格式：裸版本，原样）
- 本地调整：versions.sh / batch_build.sh / files/ 照搬（versions.sh 排除 0.4.15）
- 版本检测：get_versions.sh（脚本检测）

## 特殊逻辑

- **非标准构建形态**（build.entry 覆写，同 docker 项目模式）：构建自身以
  docker 进行（上游 Makefile `ci` = docker build，产物为 `docker save` 的
  镜像 tar），须在宿主机执行 build_on_host.sh（挂载 docker.sock 的容器内
  调宿主 daemon）。build_on_host.sh 已 BASH_SOURCE 自包含化

- 收编时唯一契约改动：产物目录由 `dists/{proj}-{version}` 对齐为
  `dists/{version}`（build.py 收集约定），产物文件命名不变
- 多版本批量（versions.sh/batch_build.sh，若在）保留为手动工具；流水线
  为单版本：cron 构建最新，workflow_dispatch 可指定版本

## 重测发布

gh release delete {tag} --repo loongarch64-releases/klipper-lb --yes 后重新触发。
