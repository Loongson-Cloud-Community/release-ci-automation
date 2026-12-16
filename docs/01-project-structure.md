# 01 — 项目架构

该文档是项目架构，主要描述「仓库现在长什么样、每个部分干什么、约束是什么」。

## 仓库目录树

```
config.yml                          ← 全局配置（release_org、token_secret）
AGENTS.md                           ← 仓库入口：文档路由 + 修改权限
docs/
├── 01-project-structure.md         ← 本文件
├── 02-add-project.md               ← 新增项目流程 + 项目 AGENTS.md 模板规范
└── 03-maintenance-log.md           ← 维护记录（追加式）

tools/
└── build.py                        ← 统一构建入口（所有项目共用）

projects/{project}/
├── AGENTS.md                       ← 项目级 AI 上下文（与上游派生关系、特殊逻辑）
├── config.yml                      ← 项目声明式配置
├── get_versions.sh                 ← 自定义版本脚本（version_source.type=script 时必填）
├── Dockerfile.build                ← 构建镜像定义（构建约定，不在 config 中声明）
├── patches/                        ← 项目补丁（可选）
└── process_version.sh              ← 容器内自包含构建入口（构建约定）

.github/workflows/
├── release-{project}.yml           ← 每项目一个薄封装（定时 + 手动触发）
├── build.yml                       ← 可复用：仅构建验证（--test）
└── build-release.yml               ← 可复用：构建 + 发布（--release）
```

## 文件职责

| 文件 | 性质 | 职责 |
|------|------|------|
| `config.yml` | 配置 | release 目标 org 默认值；token secret 名（workflow 须一致） |
| `tools/build.py` | 工具 | 版本检测 → skip 检查 → docker 构建 → 发布 release |
| `projects/{p}/config.yml` | 配置 | 项目标识、版本来源、release 覆盖项（均省略时走默认） |
| `projects/{p}/get_versions.sh` | 脚本 | stdout 输出版本号，每行一个；仅 `version_source.type=script` 时被调用 |
| `projects/{p}/Dockerfile.build` | 构建约定 | 构建镜像定义，内容与上游/项目需求一致 |
| `projects/{p}/process_version.sh` | 构建约定 | 容器内自包含：`$1`=版本号，克隆上游、构建，产物输出 `/workspace/dists/{version}/` |
| `projects/{p}/patches/` | 资产 | 项目补丁，由 process_version.sh 自行应用 |
| `.github/workflows/release-{p}.yml` | CI | cron 定时 + workflow_dispatch（可传 version），调 build-release.yml |
| `.github/workflows/build-release.yml` | CI | 可复用：`python3 tools/build.py --release`，GH_TOKEN=secrets.RELEASE_TOKEN |

## config.yml schema

### 全局（`config.yml`）

```yaml
release_org: "loongarch64-releases"   # release.repo 缺省时的目标 org
token_secret: "RELEASE_TOKEN"         # 跨仓库发布 PAT 的 secret 名
```

### 项目（`projects/{p}/config.yml`）

```yaml
project:                              # 必填
  name: mariadb                       # 必填；必须与目录名一致

version_source:                       # 必填（内置检测 或 自定义覆盖）
  type: github_releases               # github_releases | script
  repository: "MariaDB/server"        # type=github_releases 时必填
  tag_regex: "^mariadb-([0-9.]+)$"    # 可选：从 tag 提取版本号（取捕获组 1）
  script: get_versions.sh             # type=script 时必填；stdout 每行一个版本
  exclude: []                         # 可选：跳过名单

release:                              # 可选；全省略走默认
  repo: "loongarch64-releases/mariadb"   # 默认 {release_org}/{name}
  tag: "mariadb-{version}"               # 默认 {version}
  title: "mariadb-{version}"             # 默认 {version}
  assets: "dists/{version}/*"            # 默认 dists/{version}/*

build:                                # 可选；仅覆盖默认构建约定时出现
  entry: process_version.sh            # 覆盖构建入口（项目目录内脚本，$1=版本号）
```

### 约束规则

| 规则 | 说明 |
|------|------|
| `project.name` | 必须与 `projects/{project}/` 目录名一致 |
| `version_source.type` | 仅 `github_releases`（内置检测）与 `script`（自定义覆盖）两种 |
| 手动指定版本 | `build.py <dir> <version>` / workflow_dispatch.inputs.version 覆盖一切检测 |
| `release.*` 模板变量 | 只允许 `{version}` 占位符 |
| `assets` | 相对项目目录的 glob，构建产物必须落在 `dists/{version}/` |
| `build.entry` | 项目目录内脚本路径；声明后宿主机直接执行 `bash <entry> {version}`，跳过默认 docker 约定；产物契约不变 |
| 产物形态 | `dists/{version}/` 下平铺为文件（不含子目录），作为 release 资产 |

## 构建约定（默认强制；`build.entry` 可覆盖调用方式）

所有项目一律在 docker 中构建，命令形态唯一：

```bash
docker build -t {name}-builder -f projects/{p}/Dockerfile.build projects/{p}
docker run --rm -v projects/{p}:/workspace -e VERSION={version} \
    {name}-builder /bin/bash /workspace/process_version.sh {version}
```

- `process_version.sh` 自包含（参考 `gh/process_version.sh` 风格）：
  `$1`=版本号；`/workspace` 为项目目录挂载；克隆上游、打补丁、编译、打包全部
  在脚本内完成；产物输出 `/workspace/dists/{version}/`
- 构建脚本自己持有上游引用（org/repo 写在脚本内），config 只负责版本检测与发布

覆盖语义（`build.entry` 声明时）：跳过上述两条 docker 命令，改为在宿主机
直接执行 `bash projects/{p}/<entry> {version}`。适用于自身已管理 docker/工具链
用法的项目（如以 `docker buildx bake` 在容器内构建的项目，再套 builder 容器
会嵌套 docker 且破坏其流程）。入口脚本契约与默认一致：`$1`=版本号、
自包含、产物落 `dists/{version}/`。

## build.py 外部接口（不可随意变更）

```
python3 tools/build.py <project_dir> [version] [选项]

位置参数:
  project_dir        项目目录（如 projects/ci-test）
  version            可选；手动指定版本号，覆盖版本检测

选项:
  --test, -t         测试模式：强制构建、不发布、不做 skip 检查
  --dry-run, -n      仅打印命令，不执行（零副作用）
  --versions, -V     仅输出版本号（stdout 纯数据，每行一个）
  --release          构建后发布 GitHub Release 到 release.repo
```

### 数据流

```
build.py projects/{p}
  ├─ 读 config.yml → 版本来源：
  │     type=github_releases → GET /releases/latest（带 token，输出校验：非空非 null）
  │     type=script          → 脚本 stdout（每行一个，纯数据）
  │     手动 version 参数     → 覆盖以上一切
  ├─ tag_regex 提取 / exclude 过滤 / 格式白名单校验
  ├─ gh release view {tag} --repo {release.repo} → 已存在则跳过（release 即记录）
  ├─ docker build -t {name}-builder -f Dockerfile.build . （统一命令）
  ├─ docker run … {name}-builder /bin/bash /workspace/process_version.sh {version}
  │     → dists/{version}/
  └─ (--release) 生成 manifest.json 构建清单（产物 name/size/sha256，临时目录）
       gh release create {tag} --repo {release.repo} --title … dists/{version}/* manifest.json
```

## 关键约束

1. **构建默认只在 docker 中进行**：入口唯一 `process_version.sh`，Dockerfile 唯一
   `Dockerfile.build`，镜像名唯一 `{name}-builder`；config 默认不出现任何 build
   配置。例外仅 `build.entry`（调用方式覆盖），入口契约不许变。
2. **版本检测带认证且强校验**：GitHub API 调用带 Authorization；版本输出必须非空、
   非 "null"、匹配 `[0-9A-Za-z][0-9A-Za-z._+-]*`，否则直接退出（限流/异常不得流入构建）。
3. **gh 调用一律显式 GH_TOKEN**（CI 中注入 secrets.RELEASE_TOKEN），不做
   `gh auth status` 预检查（env token 注入方式下该检查不可靠）。
4. **release 即记录**：skip 判断只看目标仓库 release 是否存在，不维护
   processed_versions.txt 之类的状态文件。
5. **构建清单随 release 发布**：`--release` 时 build.py 统一生成
   `manifest.json`（schema_version/project/version/tag/repo/upstream/arch/
   build_time + artifacts[name/size/sha256]），作为 release 资产上传，
   供刮削端按固定文件名抓取；项目脚本不自产清单。
6. **--dry-run 零副作用**；`--versions` stdout 只输出纯数据，调试信息只能走 stderr。
7. **workflow 不写项目逻辑**：薄封装只有 cron/dispatch 与 `project:` 参数，
   逻辑全部收敛在 tools/build.py，防止笔误在多 workflow 间扩散。
8. **--test 与 --release 互斥**；只有 `--release` 会创建 release。
9. **定时触发窗口**：所有 workflow 的 cron 必须落在北京时间 22:00–06:00
   （GitHub cron 为 UTC，即 14:00–22:00 时段）。新增/修改定时一律遵守；
   窗口内时间不做统一排程，按项目名散列随机分布即可（预期后续会有
   上百条流水线，散列天然均匀、无需人工错峰）。

## CI 结构

| workflow | 触发 | 行为 |
|----------|------|------|
| `release-{p}.yml` | cron 定时 + workflow_dispatch（可传 version） | 调 build-release.yml（`secrets: inherit`） |
| `build-release.yml` | workflow_call | `build.py --release`，GH_TOKEN=secrets.RELEASE_TOKEN |
| `build.yml` | workflow_call | `build.py --test`，仅构建验证，无需 token |

## 跨仓库认证（fine-grained PAT）

`GITHUB_TOKEN` 只能写当前仓库；流水线集中在本仓库、release 发布到
`loongarch64-releases/<project>`，必须使用 fine-grained PAT：

- PAT 范围：org `loongarch64-releases` 全部仓库，Contents: Read and write
- 存放：本仓库 Actions secret `RELEASE_TOKEN`（名称与根 config.yml `token_secret` 一致）
- 用法：build-release.yml 中 `GH_TOKEN: ${{ secrets.RELEASE_TOKEN }}`，
  build.py 的 gh 调用继承该 env
