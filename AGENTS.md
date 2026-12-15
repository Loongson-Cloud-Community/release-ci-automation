# Release CI Automation

## 项目用途

LoongArch64 二进制/软件 release 构建流水线的集中仓库：流水线、构建脚本、项目配置
全部集中在此，构建产物发布到 loongarch64-releases/<project> 各仓库的 GitHub
Release 中（项目仓库只作 release 载体）。

## 文件地图

| 文件 | 功能 | 性质 |
|------|------|------|
| `AGENTS.md`（本文件） | 文档路由 + 场景指引 + 修改权限契约 | 入口 |
| `docs/01-project-structure.md` | 仓库结构、config schema、build.py 接口、数据流、关键约束 | 规范（描述现状） |
| `docs/02-add-project.md` | 新增项目流程 + 项目 AGENTS.md 模板规范 | 规范 |
| `docs/03-maintenance-log.md` | 已修复问题与根因，累积经验；只追加 | 日志（发生过什么） |
| `config.yml` | 全局配置（release 目标 org、token secret 名） | 配置 |
| `projects/{project}/AGENTS.md` | 该项目与上游的派生关系、特殊逻辑说明 | 项目级上下文 |
| `projects/{project}/config.yml` | 项目声明式配置 | 配置 |

## 调用方式

```bash
python3 tools/build.py projects/ci-test              # 检测版本并构建（release 已存在则跳过）
python3 tools/build.py projects/ci-test 0.0.1        # 手动指定版本构建
python3 tools/build.py --test projects/ci-test       # 测试构建（强制、不发布）
python3 tools/build.py --dry-run projects/ci-test    # 仅打印命令（零副作用）
python3 tools/build.py --versions projects/ci-test   # 仅输出版本号（stdout 纯数据）
python3 tools/build.py --release projects/ci-test    # 构建 + 发布到目标仓库 Release
```

## 修改权限矩阵

| 文件 | 何时允许改 | 修改方式 |
|------|-----------|---------|
| 本文件 | 新增/删除文档、工具或调用方式变化 | 一次性改 |
| docs/01 | 仓库结构 / config schema / build.py 接口实际变化 | 随代码同步改 |
| docs/02 | 新增项目流程变化 | 随流程同步改 |
| docs/03 | 任何修复、踩坑、经验 | 只追加，永不改写/删除历史条目 |
| `projects/{p}/AGENTS.md` | 该项目代码与上游关系变化 | 随项目代码同步改；禁止写全局信息 |
| `config.yml` / `projects/{p}/config.yml` | 构建/发布需要 | 按需改；影响面大时在 03 记一条 |
