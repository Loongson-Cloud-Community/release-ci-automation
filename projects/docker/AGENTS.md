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
- 流程：resolve（锁文件优先）→ build-release → verify → 收集到
  `dists/{version}/`（平铺，仅构建成功的 RPM 包：containerd.io、docker-ce、
  docker-ce-cli、docker-ce-rootless-extras、buildx/compose 插件与元包）
- 构建策略（用户指令）：**不做包签名、不生成 repo 元数据**（SHA256SUMS、
  签名、GPG 公钥等一律不产出不上传），仅上传构建成功的 RPM 包。
  `scripts/sign-release.sh` 保留作为手动工具，CI 流程不再调用；签名密钥
  不再是流水线前置条件
- 版本锁文件 `releases/anolis-23/docker-<version>.env`：已存在则复用
  （可复现构建），不存在则 `resolve-release.sh` 自动生成（可事后审阅提交）

## 本地调整（相对迁移快照）

- `scripts/build-release.sh` / `scripts/verify-release.sh`：`docker buildx bake
  --var K=V` 全部改为环境变量传递（`--var` 不是 buildx 参数；实测 bake HCL
  变量可被同名环境变量覆盖）
- `process_version.sh`：`PLATFORM` 变量改小写 `platform` 避免与锁文件
  source 冲突

## 机器环境要求（不在脚本中配置，由机器统一提供）

- bake 的 provenance attestation 需要 docker-container 驱动的 buildx 引擎；
  官方 moby/buildkit 镜像无 loong64 manifest，须用
  `lcr.loongnix.cn/library/buildkit:latest`（buildkitd）
- cloud-builder-02 与开发机均已把 `loongson` builder（docker-container +
  上述镜像 + buildkitd.toml entitlements）设为默认引擎，所有构建自动使用；
  脚本不做任何机器环境配置

## 重测发布

```bash
gh release delete <version> --repo loongarch64-releases/docker --yes
```
后重新触发。注意 build-release.sh 拒绝重复产物目录，入口已自动清理
`out/releases/` 与 `dists/` 下对应版本。
