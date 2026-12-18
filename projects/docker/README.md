# LoongArch Docker Release Builder

以 Docker 版本为主入口，解析 Docker Engine、CLI、containerd 和 runc 的版本，
再调用 [docker/packaging](https://github.com/docker/packaging) 构建 LoongArch
RPM，覆盖三个发行版：Anolis 23、Loongnix Server 23、openEuler 24.03
（产物靠 dist tag `.an23` / `.lns23` / `.oe2403sp4` 区分）。
本仓库只负责构建和签署 RPM，不生成或发布 YUM 仓库。

## 快速构建

环境要求：

- 原生 LoongArch Linux
- Docker 和 Buildx，推荐使用 `docker-container` builder

不需要单独维护 `docker/packaging`。构建脚本会按照 `upstream.env` 中锁定的
提交，将它拉取到本仓库的 `build/upstream/`，并自动应用本地补丁。
拉取后还会把官方 Dockerfile 的 `docker/dockerfile:1` 前端替换为 LCR 的
LoongArch 镜像 `lcr.loongnix.cn/docker/dockerfile:1`，各发行版配置位于
`platforms/<platform>.env`（anolis-23 / loongnix-server-23 / openeuler-24.03）。

LoongArch 补丁还负责使用完整 Go 镜像引用、LCR Alpine 镜像、关闭不可达的
Go sumdb，并在当前 BuildKit 不支持 SBOM scanner 时仅保留 provenance。

首次构建：

```bash
export DOCKER_VERSION=29.10.1
export PLATFORM=anolis-23

./scripts/resolve-release.sh "$DOCKER_VERSION" "$PLATFORM" \
  > "releases/$PLATFORM/docker-$DOCKER_VERSION.env"

./scripts/build-release.sh "releases/$PLATFORM/docker-$DOCKER_VERSION.env"
./scripts/verify-release.sh "releases/$PLATFORM/docker-$DOCKER_VERSION.env"
./scripts/sign-release.sh "releases/$PLATFORM/docker-$DOCKER_VERSION.env"
```

构建结果按发布版本收集到本仓库内部：

```text
build/upstream/docker-packaging-<commit>/bin/pkg/
out/releases/docker-<version>-anolis23-loongarch64-r<release>/
  Packages/
  SHA256SUMS
  release.env
```

执行 `sign-release.sh` 后还会生成 RPM 签名对应的公钥、
`SHA256SUMS.asc`，并重新计算签名后的 RPM 校验和。

## 版本解析

`resolve-release.sh` 读取：

```text
https://raw.githubusercontent.com/docker/docker/docker-v<VERSION>/Dockerfile
```

自动提取：

```text
CONTAINERD_VERSION
RUNC_VERSION
TINI_VERSION
```

并生成一个可直接 `source` 的 `.env` 锁文件。Go 版本和基础镜像位于 `platforms/<platform>.env`，由人工维护。

## 构建内容

`build-release.sh` 顺序调用官方 Bake target（`<distro>` 取本次平台的
`PACKAGE_DISTRO`：anolis23 / loongnixserver23 / openeuler2403）：

```text
pkg-containerd-<distro>
pkg-docker-engine-<distro>
pkg-docker-cli-<distro>
pkg-buildx-<distro>
pkg-compose-<distro>
```

对应产物包括：

```text
containerd.io
docker-ce
docker-ce-cli
docker-ce-rootless-extras
docker-buildx-plugin
docker-compose-plugin
docker-29.10.1
```

必须按包分别调用 Bake，因为 `PKG_REF` 是全局变量，而 containerd、Engine
和 CLI 使用不同的上游 ref。

构建完成后会生成版本元包，例如：

```text
docker-29.10.1
```

该元包精确依赖同一次发布中的 Engine、CLI、containerd、rootless-extras、
Buildx 和 Compose。用户可以只安装元包，避免组件版本混装。

## 签名密钥

首次签署 RPM 前生成本地签名密钥：

```bash
./scripts/init-signing-key.sh anolis-23
```

完整密钥材料保存在：

```text
secrets/gpg/
  gnupg/           GPG keyring
  public.asc       公钥
  secret.asc       私钥导出
  fingerprint      密钥指纹
  key-info.txt     密钥信息
```

`secrets/` 已被 Git 忽略。当前自动化流程使用无口令 RSA 4096 签名密钥，
目录权限限制为当前用户；该目录仍需单独离线备份，禁止提交或上传。

## RPM 签名

执行：

```bash
./scripts/sign-release.sh releases/anolis-23/docker-29.10.1.env
```

签名流程会：

1. 签名本次发布目录中的全部 RPM。
2. 使用 `rpm --checksig` 校验签名。
3. 重新生成签名后 RPM 的 `SHA256SUMS`。
4. 签署 `SHA256SUMS` 并复制公钥到发布目录。

本地输出：

```text
out/releases/docker-29.10.1-anolis23-loongarch64-r1/
```

仓库服务在增加新版本时，应将新 RPM 加入累计包目录，然后对全部 RPM 重新
执行 `createrepo_c`。RPM 包签名和仓库元数据签名是两件事：

- `gpgcheck=1` 校验 RPM 自身的签名。
- `repo_gpgcheck=1` 校验 `repodata/repomd.xml` 的签名。

如果仓库启用了 `repo_gpgcheck=1`，必须在 `createrepo_c` 生成最终
`repomd.xml` 后签署它：

```bash
gpg --batch --yes --armor --detach-sign \
  --local-user "<fingerprint>" \
  --output repodata/repomd.xml.asc \
  repodata/repomd.xml
```

本仓库负责 RPM 包签名；仓库元数据生成和 `repomd.xml` 签名由下游仓库流程负责。

## 目录

```text
scripts/resolve-release.sh   解析并锁定组件版本
scripts/prepare-packaging.sh 拉取上游并应用补丁
scripts/build-release.sh     构建并收集 RPM
scripts/verify-release.sh    验证 RPM 和运行命令
scripts/sign-release.sh      签署 RPM 和校验和
platforms/                   人工维护的 OS、Go 和基础镜像
upstream.env                 固定打包仓库和上游地址
releases/                    生成的版本锁文件
patches/                     LoongArch 补丁
docker-bake.loongarch.hcl    LoongArch 三发行版 / loong64 Bake override
```
