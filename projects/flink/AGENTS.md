# flink

Apache Flink 的 LoongArch64 原生构建，产出
`flink-<ver>-bin-scala_2.12.tgz` 二进制发行包。源自旧舰队仓库
loongarch64-releases/flink 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/apache/flink（tag 格式：`release-2.3.0`，版本号
  = tag 原样；上游只发 tag 不发 GitHub Releases）
- 本地调整：`patches/patch.sh` 四个处理（与旧舰队一致）：
  1. 注入 loongarch64 maven profile（maven.loongnix.cn 仓库，netty 等
     native 构件来源）；
  2. presto-hive / hadoop-apache2 依赖排除 log4j 1 与 reload4j；
  3. flink-runtime-web 注入 loongarch64 profile：跳过 frontend-maven-plugin
     改用本地 npm（镜像预装 loong64 node）；
  4. 多版本处理：1.19.2–2.1.2 区间 rollup 换 `@rollup/wasm-node`（该区间
     依赖的 rollup 不支持 loongarch）
- 版本检测：get_versions.sh（`git ls-remote` tag 过滤
  `^release-[0-9]+\.[0-9]+\.[0-9]+$` 取最新，stdout 纯数据）

## 特殊逻辑

- 构建用 `mvn clean package` 直跑（镜像预装 maven **3.8.6**，版本锁死：
  flink enforcer 精确要求 `[3.8.6,3.8.6]`）——旧舰队用 `./mvnw`，
  maven-wrapper 发行包下载的 SHA-256 校验是已知失败点（下载损坏类），
  预装 maven 绕过之，构建语义不变
- 下载加固：central 走 aliyun 镜像（settings.xml，loongnix 仓库不受影响）、
  wagon 重试 5 次、`.m2` 持久化到 `/workspace/build/.m2`（挂载目录，重试
  不再全量重下）——直连 central 的下载损坏 `Tag mismatch!` 是已知失败点
- 产物：NOTICE/licenses 拷入发行目录后 tar（与旧舰队一致）

## 重测发布

gh release delete {tag} --repo loongarch64-releases/flink --yes 后重新触发。
