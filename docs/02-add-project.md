# 02 — 新增项目流程

## 步骤

1. 建目录 `projects/{project}/`，写入 4 个必备文件：

   | 文件 | 内容 |
   |------|------|
   | `config.yml` | project.name + version_source（release 能省则省） |
   | `Dockerfile.build` | 构建镜像定义（按项目工具链需要选基础镜像） |
   | `process_version.sh` | 容器内自包含构建入口（约定见 docs/01「构建约定」） |
   | `AGENTS.md` | 与上游的派生关系（模板见下） |

   可选：`get_versions.sh`（version_source.type=script 时）、`patches/`、
   `build.entry`（仅当项目自身管理 docker/工具链用法、无法套默认 builder
   容器时覆盖入口，语义见 docs/01「构建约定」覆盖语义段）。

2. 本地验证：

   ```bash
   python3 tools/build.py --versions projects/{p}     # 版本检测正确
   python3 tools/build.py --dry-run projects/{p}      # 命令形态正确
   python3 tools/build.py --test projects/{p}         # 实际构建出 dists/{version}/
   ```

3. 建薄封装 `.github/workflows/release-{project}.yml`（照抄 ci-test 的，
   改 name / cron / project 参数；cron 必须落在北京时间 22:00–06:00
   （= UTC 14:00–22:00），见 docs/01「关键约束」第 9 条；不需要定时就
   去掉 schedule）。

4. 确认目标 release 仓库存在（默认 `loongarch64-releases/{project}`），
   不存在则创建（空仓库即可，仅作 release 载体）。

5. 首次跑通后在 `docs/03-maintenance-log.md` 追加一条记录。

## 项目 AGENTS.md 模板

```markdown
# {project}

一句话说明本项目构建什么、上游是哪里。

## 与上游的派生关系

- 上游：https://github.com/{org}/{repo}（tag 格式：{如 v1.2.3 / mariadb-13.2.1}）
- 本地调整：{补丁清单 / 脚本改动，逐条列出}
- 版本检测：{github_releases / get_versions.sh，归一化规则}

## 特殊逻辑

{无则写"无"。如多版本构建、组件版本抓取、产物命名规则等}

## 重测发布

gh release delete {tag} --repo {release.repo} --yes 后重新触发。
```
