# csi-driver-nfs

Kubernetes CSI NFS 驱动的 LoongArch64 原生构建，产出 `nfsplugin` 二进制。
源自旧舰队仓库 loongarch64-releases/csi-driver-nfs 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/kubernetes-csi/csi-driver-nfs（tag 格式：v 前缀，
  如 v4.13.3）
- 本地调整：`ARCH=loong64 make nfs`（与旧舰队一致）；Dockerfile.build 清除
  旧仓库 CUDA/JETPACK 模板残留 ARG，`yum` 全程加 `--disablerepo=kernel-6`
  （AnolisOS 23 kernel-6 源 404，旧舰队构建失败根因之一）
- 版本检测：github_releases + `tag_regex: ^v(.+)$` 提取裸版本号
  （既有 release 标签为裸版本 4.13.3，保持一致）

## 特殊逻辑

无。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/csi-driver-nfs --yes 后重新触发。
