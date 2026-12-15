# ci-test

测试项目，用于验证 release-ci-automation 全链路，无真实上游。

## 覆盖点

- `version_source.type=script` 自定义版本检测（get_versions.sh 固定输出 0.0.1）
- 默认构建约定：Dockerfile.build + process_version.sh，产物落 `dists/{version}/`
- release 配置全省略，走默认值（tag/title={version}，assets=dists/{version}/*）
- 跨仓库发布：release 落在 `loongarch64-releases/ci-test`

## 重测发布

skip 逻辑是「release 已存在即跳过」。要重跑发布链路，先删除已有 release：

```bash
gh release delete 0.0.1 --repo loongarch64-releases/ci-test --yes
```
