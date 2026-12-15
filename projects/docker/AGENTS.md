# docker

LoongArch64 上构建 Docker 及相关组件（containerd、CLI、rootless-extras、
buildx、compose）的 Anolis 23 RPM 包并签名发布。基于上游
[docker/packaging](https://github.com/docker/packaging)（锁定提交，见
`upstream.env`）。

## 与上游的派生关系

- 上游：docker/packaging（`upstream.env` 锁定 commit）、版本解析来源
  docker/docker（tag 形如 `docker-v29.10.1`）、docker/cli（tag `v29.10.1`）
- 本地调整：`patches/docker-packaging/` 三个补丁（anolis rpm init、
  loongarch 构建适配、去掉 rhel secret mount）；Dockerfile frontend 换
  LCR 镜像（`platforms/anolis-23.env`）
- 版本检测：github_releases `docker/docker` + tag_regex 提取纯版本号

## 特殊逻辑（entry 覆盖）

- `build.entry: process_version.sh`：本项目自身通过 `docker buildx bake`
  在容器内构建，入口在宿主机直接执行，不套默认 `{name}-builder` 容器
- 流程：resolve（锁文件优先）→ build-release → verify → sign → 收集到
  `dists/{version}/`（平铺：7 个 RPM + SHA256SUMS/签名/公钥/release.env）
- 版本锁文件 `releases/anolis-23/docker-<version>.env`：已存在则复用
  （可复现构建），不存在则 `resolve-release.sh` 自动生成（可事后审阅提交）
- 签名密钥（GPG）**禁止提交**，由 runner 管理：`SIGNING_KEY_DIR` 环境变量，
  或默认查找 `/ci/secrets/docker-gpg`、`secrets/gpg`；缺失时入口
  fail-fast。发布策略为仅发布签名 RPM

## 重测发布

```bash
gh release delete <version> --repo loongarch64-releases/docker --yes
```
后重新触发。注意 build-release.sh 拒绝重复产物目录，入口已自动清理
`out/releases/` 与 `dists/` 下对应版本。
