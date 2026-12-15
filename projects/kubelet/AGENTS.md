# kubelet

Kubernetes kubelet 组件（kubernetes/kubernetes monorepo）的 LoongArch64
原生构建，产出 `kubelet` 二进制。源自旧舰队仓库 loongarch64-releases/kubelet
的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/kubernetes/kubernetes（tag 格式：v 前缀，
  如 v1.37.2）
- 本地调整：无补丁；`make all WHAT=cmd/kubelet GOFLAGS=-v GOGCFLAGS="-N -l"`
  （与旧舰队一致，仅构建 kubelet 组件）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

无。k8s monorepo 浅克隆，只构建 cmd/kubelet。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/kubelet --yes 后重新触发。
