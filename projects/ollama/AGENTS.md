# ollama

Ollama（本地 LLM 运行时）的 LoongArch64 原生构建，产出
`ollama-linux-loongarch64.tar.zst`（bin + lib zstd 打包）。源自旧舰队仓库
loongarch64-releases/ollama 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/ollama/ollama（tag 格式：v 前缀，如 v0.40.22）
- 本地调整：无补丁。旧舰队的 `patches/loongarch64.patch` 已废弃——v0.40
  上游重构后三点全部过时（GGML_CPU_ALL_VARIANTS 移入 llama.cpp、
  ggml-cpu/arch/loongarch/quants.c 随之消失、scripts/env.sh 仅上游 docker
  构建使用）。
- 构建流程（对齐上游 v0.40 Dockerfile）：
  1. `cmake -S llama/server --preset cpu -DGGML_CPU_ALL_VARIANTS=OFF` +
     build + install（llama.cpp 经 FetchContent 拉取，产物 dist/lib/ollama）
     + OpenMP 运行库随包；`GGML_CPU_ALL_VARIANTS=OFF` 因 llama.cpp 的
     多变体机制不支持 loongarch64（configure 直接报错），等价于旧补丁
     「排除 loongarch 多变体」的处理；
  2. `go build -trimpath -buildmode=pie`（版本注入同上游 scripts/env.sh）；
  3. tar zstd 打包 bin + lib，产物命名与旧舰队一致。
- 版本检测：github_releases（tag_name 原样即版本号，与既有 release 标签一致）

## 特殊逻辑

构建镜像 AnolisOS 23：yum 全程 `--disablerepo=kernel-6`（源 404 修复，同
csi-driver-nfs）；`GOTOOLCHAIN=auto`（上游 go.mod 锁定 Go 版本会漂移，
v0.40.22 要 ≥1.26.11，auto 经 goproxy.cn 按需拉工具链，同
local-path-provisioner 教训）+ `GOSUMDB=sum.golang.google.cn`（Anolis 自带
go env 的 GOSUMDB 配置会让工具链下载报 missing GOSUMDB）。

## 重测发布

gh release delete {tag} --repo loongarch64-releases/ollama --yes 后重新触发。
