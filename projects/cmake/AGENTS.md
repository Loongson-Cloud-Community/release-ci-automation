# cmake

CMake 的 LoongArch64 原生构建。源自旧舰队仓库 loongarch64-releases/cmake 的流水线迁移
（旧舰队「新布局」：process_version.sh 自包含，直接收编）。

## 与上游的派生关系

- 上游：https://github.com/Kitware/CMake（tag 格式：裸版本，原样）
- 本地调整：versions.sh / batch_build.sh 保留为手动批量工具（versions.sh 排序含 rc）
- 版本检测：get_versions.sh（脚本检测）

## 特殊逻辑

- 收编时唯一契约改动：产物目录由 `dists/{proj}-{version}` 对齐为
  `dists/{version}`（build.py 收集约定），产物文件命名不变
- 多版本批量（versions.sh/batch_build.sh，若在）保留为手动工具；流水线
  为单版本：cron 构建最新，workflow_dispatch 可指定版本

## 重测发布

gh release delete {tag} --repo loongarch64-releases/cmake --yes 后重新触发。
