# 03 — 维护记录

只追加，永不改写/删除历史条目。

## 2026-12-14 骨架建立

- 建立仓库骨架（AGENTS.md / config.yml / docs / tools/build.py / workflows），
  结构对齐 container-ci-automation。
- 新增测试项目 `projects/ci-test`：验证「版本检测 → docker 构建 → 跨仓库发布」
  全链路；固定版本 0.0.1，release 目标 loongarch64-releases/ci-test。
- 设计决策（用户确认）：
  1. config 不含 build 段：强制 docker 构建，入口统一 process_version.sh；
  2. upstream 与 version_source 合并为 version_source（内置 github_releases
     检测，type=script 自定义覆盖）；
  3. 跨仓库发布用 fine-grained PAT（secret: RELEASE_TOKEN）；
  4. 不维护 processed_versions.txt，release 即记录。
- 本规范内建的历史教训：版本检测带认证+校验（限流 null 流入构建事故）、
  gh 显式 GH_TOKEN 不做 auth status 预检查（5 项目白构建事故）、
  builder 镜像命令唯一形态（-f Dockerfile.build / tag 变量笔误事故）。

## 2026-12-15 跨仓库认证落地：fine-grained PAT 被组织策略拒绝

- 现象：fine-grained PAT（权限、仓库范围均正确配置）对组织资源的写操作一律
  403 "Resource not accessible by personal access token"，但读公共数据正常。
- 根因：组织 Settings → Personal access tokens → Fine-grained tokens 启用了
  "Restrict access via fine-grained personal access tokens"。该策略下 PAT 无法
  访问组织拥有的资源，仅保留公共资源读取（GitHub 文档原文如此），与现象完全
  吻合。loongarch64-releases 与 Loongson-Cloud-Community 两个组织均如此。
- 排查方法（可复用）：写探针（PUT contents）区分写权限；对照实验——同一
  资源用 classic PAT 读成功、fine-grained 403，锁定为 token 类型层面的组织
  策略而非 token 配置。注意：公共仓库的读操作匿名可达，不能作为 token 权限
  证据；POST /releases 缺参会先返回 422（校验先于鉴权），也不能作为权限证据。
- 另一坑：组织默认策略还要求 fine-grained PAT 有效期 ≤ 366 天，超期 token 在
  API 调用时被拒并提示调整。
- 解决：RELEASE_TOKEN 暂用 classic PAT（repo scope），实测全链路通。若后续
  组织放开 fine-grained 限制或改用 GitHub App，只需替换 secret 值，
  build.py 与 workflow 无需改动。
- ci-test 端到端验证通过：`build.py --release projects/ci-test` →
  release 0.0.1（2 个资产）落在 loongarch64-releases/ci-test；重跑正确 skip。

## 2026-12-15 首个真实项目迁移：docker-rpm（entry 覆盖机制）

- 迁入 `projects/docker-rpm/`（源自 loongarch-docker-releases 仓库快照，
  仅 git 跟踪文件；`secrets/` GPG 密钥材料按原仓库规范排除，禁止提交）。
- spec 扩展：新增可选 `build.entry` 覆盖构建调用方式——默认仍是
  `{name}-builder` 容器内跑 process_version.sh；声明后宿主机直接执行
  `bash <entry> {version}`。动因：docker-rpm 自身以 `docker buildx bake`
  在容器内构建 RPM，再套 builder 容器会嵌套 docker。入口契约不变
  （$1=版本号、自包含、产物 dists/{version}/ 平铺）。
- docker-rpm 特有约定：版本锁文件 releases/<platform>/docker-<version>.env
  已存在则复用（可复现），否则 resolve-release.sh 自动生成；GPG 签名密钥由
  runner 管理（SIGNING_KEY_DIR 或 /ci/secrets/docker-rpm-gpg），入口 fail-fast
  检查，发布策略仅签名包。
- 版本源：github_releases docker/docker，tag_regex 提取 `docker-v*` 中版本号
  （上游最新 tag 格式 docker-v29.10.2 实测确认）。
- 命名定案（用户指令）：原 loongarch64-releases/docker（moby 构建）改名
  docker-archive 归档；本项目命名为 docker（projects/docker → 发布目标
  loongarch64-releases/docker），GPG 密钥默认路径相应定为
  /ci/secrets/docker-gpg。此前记录中的 docker-rpm 为迁移过程中的暂定名。

## 2026-12-15 构建策略调整：去签名、去 repo 元数据，仅上传 RPM

- 用户指令：构建流程去掉包签名与 repo 元数据生成（SHA256SUMS/.asc/GPG-KEY），
  仅上传构建成功的 RPM 包。入口流程简化为 resolve → build → verify → 收集
  `*.rpm`；GPG 密钥不再是流水线前置（fail-fast 检查移除，签名密钥的
  runner 管理不再需要）。scripts/sign-release.sh 保留为手动工具。
- 动因：首个真实触发（run 49463127725）按设计 fail-fast 在签名密钥检查；
  签名与元数据不属于「构建 RPM」核心诉求，简化后流水线可无人工密钥操作
  端到端跑通。

## 2026-12-15 本地验证修复三连：readonly 冲突 / --var / buildx 驱动

- 全链路本地验证（`build.py --test projects/docker 29.10.2`）逐个修复：
  1. 入口 `readonly PLATFORM` 与锁文件 source 的 `PLATFORM=` 冲突
     （"PLATFORM: readonly variable"）→ 变量改小写 `platform`；
  2. `docker buildx bake --var K=V` 报 unknown flag —— `--var` 不是 buildx
     参数（v0.30 亦无）。实测 bake HCL 变量可被同名环境变量覆盖 →
     build/verify 脚本全部改为 export / `VAR=VALUE` 前缀传递；
  3. container 驱动启动 buildkit 报 "no matching manifest for linux/loong64"
     —— 官方 moby/buildkit 镜像无 loong64。改用
     `lcr.loongnix.cn/library/buildkit:latest`（buildkitd v0.23.2.m loong64，
     注意 `lcr.loongnix.cn/docker/buildkit` 是 dockerfile frontend 镜像不是
     buildkitd）。入口自动创建 docker-container builder 供 bake 使用。
- 验证通过产物：dists/29.10.2/ 平铺 7 个 RPM（containerd.io、docker-ce、
  docker-ce-cli、docker-ce-rootless-extras、buildx/compose 插件、docker 元包），
  与「仅上传 RPM」策略一致。bake 的 provenance attestation 正常生成。

## 2026-12-15 机器环境配置出脚本，统一引擎设为机器默认

- 设计原则（用户指令）：脚本不做机器环境配置（如切换执行引擎）；执行引擎
  由机器统一提供，后续所有构建跑在同一引擎上。
- cloud-builder-02 与开发机统一配置：`loongson` builder = docker-container
  驱动 + `lcr.loongnix.cn/library/buildkit:latest` + buildkitd.toml
  （insecure-entitlements: network.host / security.insecure，沿用原配置），
  `docker buildx use loongson` 设为机器默认。旧 loongson 引用的
  buildkit:0.23.0 镜像本机不存在（早已无法启动），重建解决。
- 入口脚本移除自动建 builder 的代码。已验证：统一引擎下 `docker build`
  正常出镜像且 `docker run` 可用（舰队 build_in_docker 模式不受影响），
  bake 的 attestation 正常。
- cloud-builder-02 上过渡期产物 `docker-packaging-builder` 待在途 CI 结束后
  `docker buildx rm` 清理。

## 2026-12-15 构建清单（manifest.json）+ 首批 11 个简单项目迁移

- 构建清单（用户需求：便于刮削制品）：`build.py --release` 统一生成
  `manifest.json` 作为 release 资产——schema_version/project/version/tag/
  repo/upstream/arch/build_time + artifacts[name/size/sha256（分块计算）]。
  清单在 glob 产物后生成（不含自身、无自引用），临时目录内固定文件名；
  --dry-run 零副作用不生成。项目脚本不自产清单（旧 build.sh 的 release.txt
  取消）。docs/01 已同步。
- 从旧舰队失败名单 30 个筛选 11 个简单项目迁入 projects/：minijinja、
  cadvisor、flannel、trivy、thanos、influx-cli、rabbitmqadmin-ng、
  tailwindcss、kubelet、csi-driver-nfs、local-path-provisioner。全部本地
  `build.py --test` 实构建通过。版本闭环与既有 release 标签一致：
  9 个 version=上游 tag 原样（默认 tag/title 即对齐历史，title 一行 override
  "Release {version}"）；csi-driver-nfs、local-path-provisioner 裸版本
  （tag_regex "^v(.+)$" 提取）。
- 迁移中逐项修复（旧舰队失败根因在新流水线重现并解决）：
  1. **Go 工具链（LCR golang 镜像 GOTOOLCHAIN=local）**：镜像自带 Go 必须
     满足上游 go.mod——trivy（v0.77.0 要 ≥1.27）、thanos（要 ≥1.26.10）、
     influx-cli（要 ≥1.27）升 golang:1.27；cadvisor 用 1.25 时链接报 loong64
     `unknown relocation type 110`，升 1.27 一并解决；local-path-provisioner
     的 files/Dockerfile 改 `GOTOOLCHAIN=auto`（go.mod 锁定版本随上游漂移，
     auto 经 goproxy.cn 按需拉工具链，一劳永逸）。
  2. **csi-driver-nfs**：yum 全程 `--disablerepo=kernel-6`（AnolisOS 23
     kernel-6 源 404，旧舰队失败根因之一）；清除旧仓库 CUDA/JETPACK 模板
     残留 ARG。
  3. **tailwindcss**：gnu/musl 两 Dockerfile 合并为单镜像双 libc（musl-gcc
     交叉，cdylib 用 -crt-static 同 swc 语义）；上游 rust-toolchain.toml
     锁定工具链，target std 须在源码树内 `rustup target add`（旧 musl 版
     靠 alpine 原生 host std，合并后 musl 构建报 E0463 can't find crate
     for core；且锁定工具链每次构建 rustup 下载，网络慢时 30min+）。
  4. **local-path-provisioner**：`build.entry` 覆盖（自管 docker buildx，
     同 docker 项目模式）；files/Dockerfile 的 `# syntax=` frontend 换
     `lcr.loongnix.cn/docker/dockerfile:1`（官方 frontend 镜像无 loong64）；
     版本检测用 get_versions.sh（跟踪含 rc 的全部 release——releases/latest
     会漏 rc 预发布）。
- 11 个薄 workflow `release-{p}.yml`（每日 cron 错峰 + workflow_dispatch
  手动版本）。CI 首次真实触发（--release 发布）留待用户决定时机。
- 分诊存档：dd-trace-py / polars / libdatadog / libddwaf / nodejs-wheel-musl
  （该名在 loongarch64-releases 不存在，真名 nodejs-wheel-musl）在旧舰队
  build() 是空壳从未实现（polars 的 UPSTREAM 字段还是 BerriAI/litellm
  复制残留）——属从零开发而非迁移；B 组 swc/ollama/pyroscope 与 C 组
  复杂项目（elasticsearch/kibana/logstash/flink/neo4j/milvus/ml-cpp/
  next.js/grpc-java/kong/percona-xtrabackup）留待后续批次。

## 2026-12-15 旧舰队仓库归档改名 + 发布载体重建（docker-archive 模式铺开）

- 用户指令：buildx / compose / containerd / containerd-rpm 与首批迁移的
  11 个项目的旧仓库全部停 CI 改名 `xxx-archive`（新 docker 构建已覆盖
  buildx/compose/containerd 组件；迁移完成项目旧 CI 已被集中流水线取代）。
  与 docker-archive 同规格：停用全部 workflow + 改名，不打 GitHub archive
  标记。本地克隆 remote 已同步。
- 发布载体重建（docker 先例：旧仓库归档、新仓库承接发布）：新建 11 个
  空仓库 `loongarch64-releases/<p>`（public）作为集中流水线的发布目标，
  config.yml 默认 release.repo 不变。注意重定向与新仓库二选一：一旦同名
  新仓库建立，旧名重定向即消失，不能混用。
- znley draft 发现：旧仓库里有 2026-11-07 批量创建的 draft 占位 release
  （对应各项目最新版本）。skip 检查 `gh release view` 看不到 draft → 真实
  构建，`gh release create` 会发布该 draft（created_at 保持 11-07、
  published_at 为当天）——首次触发时 minijinja 3.1.0 / cadvisor v0.61.1 /
  flannel v0.28.11 / trivy v0.77.0 / thanos v0.42.5 / influx-cli v2.9.1
  共 6 个因此落进了旧仓库（现随改名留在 xxx-archive，未删除；重建后新仓库
  会有完整同版本 release）。rabbitmqadmin-ng / tailwindcss 的最新版本旧舰队
  已发布过，skip 生效正确跳过；kubelet / csi-driver-nfs / lpp 的排队 run
  在发布前取消。
- 取消 + 重建触发：排队 run 取消避免继续发进 archive，随后 11 个 workflow
  重新触发向新载体仓库补全（重建后 manifest.json 全量覆盖）。

## 2026-12-15 归档仓库本地备份后远端删除（16 个 -archive 全清）

- 用户指令：全部 -archive 旧仓库克隆到 ~/work/release-ci 后删除远端；发布
  载体 = 每个迁移流水线对应一个仓库（11 个 `loongarch64-releases/<p>`
  已就位，batch-1 死项目无需载体）。
- 本地备份：9 个已有克隆 `git fetch --all --tags` 同步；新建克隆
  minijinja / cadvisor / flannel / trivy / thanos / containerd-rpm；
  docker-archive 由 ~/work/release-ci/docker 承接（remote 改指
  docker-archive 后 fetch，23 refs）。
- **旧名重定向陷阱**：~/work/release-ci/docker 的 remote 原指向
  `loongarch64-releases/docker.git`——该名字已被新载体仓库占用，改名重定向
  已消失，直接 fetch 会拉到空的新仓库。凡改名后同名新仓库建立过的项目，
  本地克隆 remote 必须显式改指 `xxx-archive.git`。
- 删除：16 个 -archive 全部删除（docker-archive + batch-1 4 个 + batch-2
  11 个），需 gh 凭据 `delete_repo` scope（`gh auth refresh -h github.com
  -s delete_repo`，用户执行授权）。删除后 ~/work/release-ci 各克隆即历史
  唯一存档（remote 指向已不存在的仓库，属预期）。
- 终态：loongarch64-releases 组织 = docker + ci-test + 11 个载体仓库 +
  旧舰队未迁移仓库；automation CI 发布目标为 11 个载体仓库（config 默认
  release.repo）。

## 2026-12-15 第二批迁移：swc / ollama / pyroscope

- 迁入 projects/{swc,ollama,pyroscope}，全部本地 `build.py --test` 实构建
  通过（swc v1.16.31 双 libc .so、ollama v0.40.22 tar.zst、pyroscope v2.5.1
  双二进制），版本闭环与既有 release 标签一致（tag 原样 + title override）。
  薄 workflow 3 个（cron 10/25/40 10 * * *）。
- 旧仓库终态处理：停 CI → 改名 -archive → 本地克隆备份（ollama 复用现有
  克隆并改 remote，swc/pyroscope 新克隆）→ 删除远端 → 新建同名载体仓库。
- 项目要点：
  1. **swc**：tailwindcss 同构（gnu/musl 双 libc 合并单镜像，musl-gcc 交叉、
     -crt-static、源码树内 rustup target add）；v1.15 起 binding crate 移到
     仓库根（旧舰队按版本数值分支，照搬）。
  2. **ollama**：**v0.40 上游大重构**，旧 patches/loongarch64.patch 三点全部
     过时废弃（GGML_CPU_ALL_VARIANTS 移入 llama.cpp、quants.c 消失、
     env.sh 仅上游 docker 用）；新流程 = `cmake -S llama/server --preset cpu
     -DGGML_CPU_ALL_VARIANTS=OFF`（llama.cpp 多变体不支持 loongarch64，
     configure 直接报错——旧补丁同一问题的现代版）+ `go build -buildmode=
     pie` + tar zstd bin/lib。构建镜像修复链：yum `--disablerepo=kernel-6`
     （同 csi-driver-nfs）、`GOTOOLCHAIN=auto`（go.mod 要求漂移，v0.40.22
     要 ≥1.26.11）、`GOSUMDB=sum.golang.google.cn`（Anolis go env 配置致
     工具链下载报 missing GOSUMDB）。
  3. **pyroscope**：yarn UI + `make go/bin` 双二进制；patches/patch.sh 按
     yarn.lock 版本从 loongarch64-releases/{rolldown,lightningcss} 下载
     loong64 native binding 替换 UI 依赖；构建镜像 node v26.5.0
     （unofficial-builds）+ corepack + golang:1.27（Go 要求漂移教训）。

## 2026-12-16 第三批迁移：flink / neo4j（Maven 系）

- 迁入 projects/{flink,neo4j}，本地 `build.py --test` 实构建通过
  （flink release-2.3.1 → flink-2.3.1-bin-scala_2.12.tgz 640MB；
  neo4j 5.26.35 → neo4j-community-5.26.35-SNAPSHOT-unix.tar.gz 119MB）。
  薄 workflow 2 个（cron 按窗口散列：flink 北京 23:31、neo4j 北京 05:46）。
  旧仓库终态同款处理（停 CI → 改名 → 备份 → 删除 → 载体 + 初始 README）。
- 版本检测：两者上游只发 tag 不发 GitHub Releases → get_versions.sh
  （git ls-remote 过滤取最新）；flink tag=release-X.Y.Z 原样、neo4j 裸版本。
- 项目要点：
  1. **flink**：patches/patch.sh 照搬（loongarch64 maven profile 注入
     loongnix 仓库、log4j/reload4j 排除、web-dashboard 本地 npm profile、
     1.19.2–2.1.2 rollup 换 wasm-node）；构建改 `mvn` 直跑（绕过 mvnw
     发行包下载 SHA 校验失败点）——**flink enforcer 精确要求 Maven
     [3.8.6,3.8.6]**，镜像预装 3.8.6 锁死（3.9.16 会被拒）；下载加固：
     central 走 aliyun 镜像（直连 central 的下载损坏 `Tag mismatch!` 为
     已知失败点，第二轮在 flink-yarn 的 aws-java-sdk-bundle 处复现）、
     wagon 重试 5 次、`.m2` 持久化到挂载目录。
  2. **neo4j**：patches/patch.sh 照搬（os-maven-plugin 1.7.1、
     UnsafeUtil/create_native_image loongarch64 识别）；修旧失败点
     Too many open files：process_version.sh 开头 `ulimit -n 65535`
     （进程级尽力提升，机器环境仍由机器统一提供）；Dockerfile 修正
     `tar -C opt/maven` 缺斜杠笔误。

## 2026-12-16 第四批迁移：logstash / kibana（重打包）+ elasticsearch（暂停发布）

- logstash / kibana 迁入并 `--test` 通过（logstash 9.6.0 →
  logstash-9.6.0-linux-loongarch64.tar.gz 487MB；kibana 9.6.0 →
  kibana-9.6.0-linux-loongarch64.tar.gz 421MB）。两者均为**重打包**（官方
  x86_64 发行包换 loong64 JDK/jruby（logstash）、loong64 node/re2.node
  （kibana）），非源码构建。载体 + 初始 README + 薄 workflow 已建
  （cron 窗口散列：北京 02:49 / 01:01）。旧仓库终态同款处理。
- elasticsearch：文件迁入、流水线用 v9.5.6 实测全通（gradle 全量构建
  933MB 产物，含 ml-cpp 组件注入），**但暂停发布**：自动版本 v9.6.0 需
  `ml-cpp-9.6.0-{deps,nodeps}.zip`，ml-cpp 构建止步 v9.5.6（败因
  sandboxed-api 依赖 libffi 的 CMake 在 loongarch64 失败，架构强相关缺
  资源，按用户指令暂停）。暂不建载体/workflow，旧仓库
  loongarch64-releases/elasticsearch 保留未动；ml-cpp 补齐后建载体+workflow
  即启用（步骤见 AGENTS.md）。
- 修复/适配记录：
  1. **logstash**：旧败点是版本 null 流入下载 URL（logstash-null-… 404），
     新流水线版本检测带校验结构性消除；patch.sh 照搬（按版本区间换
     openEuler loong64 JDK、旧版本 jruby 统一换 9.3.10.0）。
  2. **kibana**：node 版本声明位置迁移（.node-version → v9.6 的 .nvmrc /
     package.json engines.node），三级兼容读取；Dockerfile 清除 CUDA/JETPACK
     模板残留并补齐 git；先漏 /build 目录创建与 git 包，逐轮修复。
  3. **elasticsearch**：patches 五件套照搬（loongnix maven、
     linux-loongarch64-tar 发行版注入、bundled JDK 用镜像 loongson JDK
     21/23/25/26 + openjdk-27、ML 组件取 loongarch64-releases/ml-cpp 同版本
     包）；wget 全线加 `--tries=5 --timeout=60 --retry-connrefused`。

## 2026-12-16 第五批迁移：17 个「新布局」收编（全通过）

- 迁入 projects/{prometheus,node_exporter,pushgateway,promu,protobuf,
  mysqld_exporter,elasticsearch_exporter,cni-plugins,runc,podman,busybox,
  ninja,cmake,kind,klipper-lb,gh,gosu}，全部 `--test` 实构建通过。
  旧舰队这批是「新布局」（根目录 process_version.sh 自包含 + Dockerfile +
  build_on_host.sh，契约 `$1=版本`、`/workspace/dists`），直接收编，唯一
  契约改动：产物目录 `dists/{proj}-{version}` → `dists/{version}`（一行
  sed）。旧仓库终态 ×17 同款处理（备份→删除→载体 + 初始 README）；
  薄 workflow 17 个（cron 窗口散列）。
- 版本检测两型：12 个 github_releases + tag_regex `^v(.+)$`（gosu 上游
  tag 裸版本不加 regex）；5 个 get_versions.sh（busybox 走
  vda-linux/busybox_mirror 的 tag，`1_38_0` 下划线形态；ninja/cmake/kind/
  klipper-lb 照搬旧 versions.sh 语义：releases + sort -rV + 去 v，
  klipper-lb 另排除 0.4.15）。
- 多版本批量（versions.sh/batch_build.sh，7 个）保留为手动工具，流水线
  单版本化（cron 建最新 + dispatch 指定）。
- 修复记录：
  1. **promu 预装**（prometheus/node_exporter/pushgateway/mysqld_exporter/
     elasticsearch_exporter 5 个）：prometheus 系 Makefile bootstrap 从
     GitHub 拉 promu 发行包，loong64 资产缺失/旧载体资产已删时表现为
     `gzip: stdin: not in gzip format`；镜像 `go install
     github.com/prometheus/promu@v0.21.0` 预装到 /root/go/bin/promu 规避。
     **教训：node_exporter 的 Dockerfile 原引用 loongarch64-releases/promu
     旧载体 0.18.1 release 资产——旧仓库删除时 release 资产一并丢失
 （git 克隆备份不含 release assets），跨项目资产依赖需改为自包含。**
  2. **klipper-lb 非标准构建形态**：构建自身以 docker 进行（Makefile
     `ci` = docker build，产物 docker save 镜像 tar），走 build.entry
     覆写（同 docker 项目模式）+ build_on_host.sh（BASH_SOURCE 自包含化、
     `docker build -f Dockerfile.build`）；容器 CMD 直接执行
     process_version.sh 需执行位——全部脚本已统一 chmod +x（git 记录）。

## 2026-12-16 第六批迁移：12 个旧布局收编（全通过）

- 迁入 projects/{coredns,etcd,cri-tools,jq,dasel,gox,redis_exporter,
  libpathrs,dify-sandbox,dapr,podman-compose,cve-bin-tool}，全部 `--test`
  实构建通过。旧标准布局（scripts/build.sh）机械收编：目录定义块改写
  （DISTS=/workspace/dists、SRCS=/build/srcs、PATCHES=/workspace/patches）、
  丢 release.txt/chown（manifest.json 替代），prepare/build/post_build
  逐字保留。旧仓库终态 ×12 同款处理；薄 workflow 12 个（cron 窗口散列）。
- 版本链：10 个 tag 原样（etcd/cri-tools 带 v、jq- 前缀含 rc、gox 上游为
  oliver006/gox fork）、coredns tag_regex 去 v、cve-bin-tool 特殊——
  **日期滚动构建**（版本 = 构建当日 YYYYMMDD，源码取 main 分支 HEAD，
  每日 cron 自然产生新版本）。
- 修复记录：
  1. **GOTOOLCHAIN=ENV 级覆盖**（cri-tools）：go.mod 漂移到 ≥1.27.5，而
     **LCR golang 镜像自带 `ENV GOTOOLCHAIN=local` 会压过 `go env -w`
     配置**——必须 ENV GOTOOLCHAIN=auto。本批 7 个 golang 系镜像全部
     防御性加注（含 dify-sandbox 升 1.27 修 cadvisor 同款
     `unknown relocation type 110`）。
  2. **跨项目资产依赖**（redis_exporter）：其 Makefile 补丁从
     loongarch64-releases/gox 拉 gox 二进制——同名载体重建后 URL 复活，
     但需**先发布 gox 再构建 redis_exporter**（依赖序）。与 promu 教训
     对照：引用固定旧版本资产（node_exporter→promu 0.18.1）无法复活，
     引用当前版本资产（redis_exporter→gox v1.1.0）随载体重建自愈。

## 2026-12-17 第七批迁移：11 个（JS/Rust/Java/Erlang/重型，全通过）

- 迁入 projects/{rolldown,lightningcss,nx,liquibase-package-manager,jruby,
  nacos,influxdb,emqx,bazel,kapacitor,mariadb}，全部 `--test` 实构建通过。
  旧布局机械收编 + 特例：lightningcss 双 libc 合并单镜像（swc 同构）、
  influxdb 构建环境随大版本切换走 build.entry 覆写。旧仓库终态 ×11 同款；
  薄 workflow 11 个（cron 窗口散列）。
- 修复记录（本轮踩坑密集）：
  1. **jruby**：jruby-dist 的 unpack-ri-docs 用 ant `<ftp>` 拉 osuosl 的
     ruby ri 文档 deb，FTP 网络不可达——patch.sh 换 deb.debian.org HTTPS
     `<get>`（同一 deb，文档保真）。
  2. **mariadb**：build.sh 期望裸版本（内部拼 mariadb- 前缀 tag），契约传
     tag 原样会双拼（mariadb-mariadb-）——改为两种形态兼容。
  3. **emqx**：EL_VERSION 原由旧 workflow 第二参数传入（契约只传 $1），
     默认 28；Hex 直连偶发 key_list_unavailable（upyun 镜像 freshness
     过期不可用）——mix-deps-get 加 3 次重试。
  4. **influxdb**（问题最多的项目）：
     - 上游 fetch-python-standalone.bash 按相对路径设计（${tmp}/$1），
       绝对路径调用产物留在临时目录——patch.sh 直接实现下载/展开/pyo3
       配置生成，绕过上游脚本；
     - **镜像只有 curl 没 wget**（`wget: command not found`），且 patch.sh
       无 set -e 导致错误静默级联——换 curl + 全脚本严格模式；
     - pyo3 最终链接 `cannot find -lpython3.13`：stripped 包自带
       libpython3.13.so，根因是解包失败（上一条）；ln 兜底加空目标防护；
     - cargo git 依赖 SSL 瞬断（bad record mac）——
       `CARGO_NET_GIT_FETCH_WITH_CLI=true`（git CLI 抗瞬断）；
     - entry 模式项目目录持久化：失败残留 srcs/ 挡下次克隆——build.sh
       clone 前清理（容器内 root 自删，勿在宿主侧 sudo 清理）。
  5. **patch 工具教训**：replace_all 模糊匹配曾误伤相邻同构块
     （emqx 的构建步被替换成重复依赖块）——批量替换后必须 diff 复核。

## 2026-12-17 更正：第七批 emqx 实为暂停（前条「全通过」记录有误）

- 前条第七批记录的「全部 --test 通过」有误：emqx 实际未通过（轮询误判了
  运行中状态）。emqx 卡在 **Hex 注册表网络资源**：repo.hex.pm 构建网络
  完全不通（15s 超时），upyun 镜像注册表缓存坏死（freshness_expired，
  5×2min 重试无效），builds.hex.pm 不代理注册表——按用户「架构/资源
  受阻即暂停」规则暂停。其余 10 个通过结论不变。
- 处理：emqx workflow 已 disable（防 nightly 空跑）；载体/README 保留；
  启用条件见 projects/emqx/AGENTS.md。

## 2026-12-15 载体仓库初始化：14 个空白仓库补初始 README

- 现象：向无任何提交的空仓库发 release 会报错（release/tag 需要仓库已有
  commit）。batch-1 11 个载体 + B 组 swc/ollama/pyroscope 共 14 个载体
  仓库创建后一直未提交（docker / ci-test 已有「初始 README」提交）。
- 处理：与 docker 载体 README 同款补「初始 README」单提交（znley，
  `gh api PUT contents` 创建初始提交，branch=main）：`# {p}
  (LoongArch64 Releases)` 标题 + 产物一句话 + release-ci-automation
  流水线链接。14 个仓库 HEAD 与 README 均已验证就位。
- 与 docker README 的一处有意差异：省略「历史构建见 xxx-archive」引用行
  ——16 个 -archive 远端已全部删除，链接必然 404（历史仅存
  ~/work/release-ci 本地备份）。docker README 中该行链接现已失效，
  是否修订留待用户决定。

## 2026-12-18 docker 三发行版扩展（loongnix-server:23 / openeuler:24.03）

- 新增 `platforms/{loongnix-server-23,openeuler-24.03}.env`、bake 两个
  `_distro-*` target、`process_version.sh` 三平台循环；产物 `dists/{version}/`
  平铺靠 dist tag 区分（`.an23` / `.lns23` / `.oe2403sp4`），meta 包同理。
- 踩坑 1（补丁幂等）：新补丁若插在 `anolis*` 与 `rockylinux8` 之间，会破坏 0001
  hunk 的连续上下文（fedora→anolis→rocky 块），prepare-packaging 的
  reverse-check 幂等检查失效且 forward apply 也失败。插入点必须避开既有补丁的
  上下文块（0004 改到 `fedora*)` 之前）；新补丁落地后必须验证：全部补丁
  `git apply --reverse --check` 通过 + prepare-packaging 连跑两遍幂等。
- 踩坑 2：上游 verify.Dockerfile 用 `yum install` 做安装测试，loongnix-server
  镜像只有 dnf（anolis/openeuler 带 yum 所以此前未暴露）→ 0005 改
  `dnf install`；engine/buildx/compose 的 verify 走 `rpm --install` 不受影响，
  credential-helpers 不在构建清单未动。
- 踩坑 3：verify-release.sh 未绝对化 RELEASE_FILE，随后 `cd` 进 packaging 目录
  使相对路径失效——process_version 传绝对路径不触发，README 相对路径示例必踩
  → 补与 build-release.sh 同款绝对化。
- 踩坑 4（openEuler %dist）：镜像内 rpm 无 %dist 宏（其自家包 `.oe2403sp4` 由
  上游构建注入）→ 0004 在 rpm-init 分支写 `/etc/rpm/macros.dist`；meta 包走
  `RPM_DIST` 字段（platform env → 锁文件 → rpmbuild --define），两处与
  platforms/openeuler-24.03.env 需保持一致。另：openEuler 容器中文 locale 使
  meta spec 的 `date '+%a %b %d %Y'` 产出「五 12月 18」，rpm 报 bad date
  → `LC_ALL=C date`。
- 踩坑 5：build-release.sh 的 6 包计数与 build-meta-rpm.sh 的 find_rpm 原为
  全树统计，第二发行版建成后会数量校验误报（12≠6 / found 2）→ 按
  `-path "*/${PACKAGE_DISTRO}/*"` 限定发行版子目录。
- 本地 `--test` 21 包（7×3）全通过；旧 29.10.2 release 按 AGENTS 重测流程删除，
  CI run 50227253789 触发三发行版发布（结果自行跟踪）。

## 2026-12-23 dasel 历史版本批量回填（v3.4.1 → v3.12.1）

- 背景：dasel 旧舰队只留 v3.12.1（自动检测最新）与 v3.4.1（历史试构建），
  中间 12 个历史版本缺失。上游 v3.4.1..v3.12.1 共 14 个 release（tag 原样）。
- 做法：流水线 dispatch 单版本，批量 = 循环 `gh workflow run release-dasel.yml
  --ref main -f version=vX.Y.Z`（按旧→新顺序触发 12 个缺失版本）。已存在的
  release 由 build.py 跳过检查自动 skip，无需先删（重测才走 AGENTS 删除流程）。
- 结果：12 run 全部 success，loongarch64-releases/dasel v3.4.1..v3.12.1 共
  14 个 release 齐备（各带 manifest.json）。自托管 runner 单并发、队列串行
  消费，全程无资源争抢；调度 cron 恰在队列尾部插队一次（检测最新 → 已存在
  skip，无影响）。
- 经验：批量触发后必须逐 run 核对 conclusion + 目标仓库 release 清单（本次
  前置的 v3.4.1 首个 run 51212771399 曾瞬态失败、重触发即成功，失败日志
  `gh run view --log` 拉取为空不可考）。

## 2026-12-23 influxdb v2.10.3 首触发失败：Go 模块代理 TLS 瞬断

- 现象：dispatch 触发 v2.10.3（2.x 线首个 CI 构建，产物 influxd 裸二进制），
  prepare 阶段 patch.sh 的 `go get go.etcd.io/bbolt@v1.3.12` 拉
  proxy.golang.org 报 `local error: tls: bad record MAC` 即中断（run
  51218982671）。与 2026-12-17 influxdb 3.x cargo SSL 瞬断同类。
- 处理：patch.sh v1/v2 分支的 go get / go mod tidy 全部包 retry（3 次、
  间隔 5s，同 mix-deps-get 惯例）；若仍复发再考虑 GOPROXY 镜像回退。
- 教训：该 self-hosted run 的失败定位要走
  `gh api repos/{repo}/actions/jobs/{job_id}/logs`——`gh run view --log`
  对这类 run 恒返回空（dasel 瞬断失败当时因此不可考）。
