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
