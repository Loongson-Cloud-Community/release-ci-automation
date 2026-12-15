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
