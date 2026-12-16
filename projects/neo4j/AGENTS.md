# neo4j

Neo4j 图数据库（community unix 发行包）的 LoongArch64 原生构建，产出
`neo4j-community-<ver>-SNAPSHOT-unix.tar.gz`。源自旧舰队仓库
loongarch64-releases/neo4j 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/neo4j/neo4j（tag 格式：裸版本，如 5.26.33；
  上游只发 tag 不发 GitHub Releases）
- 本地调整：`patches/patch.sh`（与旧舰队一致）：os-maven-plugin 升 1.7.1、
  UnsafeUtil / create_native_image 增加 loongarch64 架构识别
- 版本检测：get_versions.sh（`git ls-remote` tag 过滤
  `^[0-9]{1,2}\.[0-9]+\.[0-9]+$` 取最新，stdout 纯数据）

## 特殊逻辑

- 修旧舰队失败点（Maven javac Too many open files）：process_version.sh
  开头 `ulimit -n 65535`（进程级尽力提升；机器环境由机器统一提供。若仍
  不足，考虑降 `-T1C` 并记 docs/03）
- 产物：packaging/standalone/target/neo4j-community-<ver>-SNAPSHOT-unix.tar.gz
  直拷（SNAPSHOT 后缀来自上游构建版本命名，与旧 release 一致）

## 重测发布

gh release delete {tag} --repo loongarch64-releases/neo4j --yes 后重新触发。
