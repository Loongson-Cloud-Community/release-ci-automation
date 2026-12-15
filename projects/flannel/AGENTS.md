# flannel

flannel（容器网络 CNI）的 LoongArch64 原生构建，
产出 `flannel-<TAG>-linux-loong64.tar.gz`。源自旧舰队仓库
loongarch64-releases/flannel 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/flannel-io/flannel（tag 格式：v 前缀，如 v0.28.10）
- 本地调整：`patches/flannel.patch`（为 Makefile 增加 `tar.gz-loong64`
  目标：原生编译 flanneld 并打包）
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

无。`make tar.gz-loong64` 单命令产出 tar.gz（含 flanneld、mk-docker-opts.sh、
README.md）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/flannel --yes 后重新触发。
