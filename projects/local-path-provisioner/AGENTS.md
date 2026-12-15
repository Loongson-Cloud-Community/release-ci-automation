# local-path-provisioner

Rancher local-path-provisioner（Kubernetes 本地路径动态置备）的 LoongArch64
原生构建，产出 `local-path-provisioner-loong64` 静态二进制。源自旧舰队仓库
loongarch64-releases/local-path-provisioner 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/rancher/local-path-provisioner（tag 格式：v 前缀，
  如 v0.0.37-rc2）
- 本地调整：`files/`（本地 Dockerfile + scripts/build + scripts/version 覆盖，
  构建时拷入源码树）；构建方式为 `docker buildx build --target binary`
  （以上游 Dockerfile 在容器内构建，GOARCH=loong64 静态链接）；files/Dockerfile
  的 `# syntax=` frontend 换 LCR 镜像 `lcr.loongnix.cn/docker/dockerfile:1`
  （docker/dockerfile 官方镜像无 loong64 manifest，同 docker 项目处理）；
  基础镜像 golang:1.27-alpine + `GOTOOLCHAIN=auto`（上游 go.mod 锁定 Go
  版本会漂移，如 v0.0.39-rc1 要 ≥1.27.5，auto 按需经 goproxy.cn 拉工具链）
- 版本检测：get_versions.sh（跟踪全部 release 含 rc，倒序取最新，输出裸
  版本号——`releases/latest` 会漏掉 rc 预发布，不能用内置检测）

## 特殊逻辑（entry 覆盖）

- `build.entry: process_version.sh`：项目自管 docker 用法（buildx 容器内
  构建），入口在宿主机直接执行，不套默认 `{name}-builder` 容器（同 docker
  项目模式）。产物契约不变：`dists/{version}/` 平铺为文件
- 产物命名 `local-path-provisioner-loong64`（files/scripts/build 中定）

## 重测发布

gh release delete {tag} --repo loongarch64-releases/local-path-provisioner --yes 后重新触发。
