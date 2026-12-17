# jruby

jruby/jruby 的 LoongArch64 原生构建。源自旧舰队仓库
loongarch64-releases/jruby 的流水线迁移（旧标准布局 scripts/build.sh →
process_version.sh 收编）。

## 与上游的派生关系

- 上游：https://github.com/jruby/jruby（构建形态：Java/Maven）
- 本地调整：`patches/patch.sh`——jruby-dist 的 unpack-ri-docs 上游用 ant
  `<ftp>` 从 rsync.osuosl.org 拉 ruby3.4 ri 文档 deb，FTP 在构建网络中
  不可达（SocketTimeout）；换成 deb.debian.org 的 HTTPS `<get>`（同一 deb，
  文档照常入包，产物保真）。旧舰队原在 10.0.2.0/10.0.3.0 的版本特判保留
- 版本检测：github_releases（tag 原样）

## 特殊逻辑

- 收编适配：目录定义块改写（DISTS=/workspace/dists、SRCS=/build/srcs、
  PATCHES=/workspace/patches），丢弃 release.txt/chown（manifest.json 替代），
  构建逻辑（prepare/build/post_build）逐字保留

## 重测发布

gh release delete {tag} --repo loongarch64-releases/jruby --yes 后重新触发。
