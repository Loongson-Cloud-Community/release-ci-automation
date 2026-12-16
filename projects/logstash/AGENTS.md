# logstash

Elastic Logstash 的 LoongArch64 发行包（重打包），产出
`logstash-<ver>-linux-loongarch64.tar.gz`。源自旧舰队仓库
loongarch64-releases/logstash 的流水线迁移。

## 与上游的派生关系

- 上游：https://github.com/elastic/logstash（tag 格式：v 前缀，如 v9.6.0；
  既有 release 标签为裸版本，tag_regex 提取）
- 流程：**重打包**（非源码构建）——下载官方 `linux-x86_64` 发行包，
  `patches/patch.sh` 替换为 loong64 JDK（openEuler openjdk 8/11/17/21 包，
  按版本区间选 LTS）与支持 loongarch 的 jruby（9.3.10.0 起支持，旧版本统一
  替换为 9.3.10.0），再打 tar
- 版本检测：github_releases + tag_regex

## 特殊逻辑

- 旧舰队败点修复：旧 get_version 匿名限流返回 null 直接流入下载 URL
  （logstash-null-linux-x86_64.tar.gz 404）——新流水线版本检测带认证+校验，
  结构性消除；wget 加 `--tries=5 --timeout=60 --retry-connrefused`
- 下载 URL 的版本不带 v（与旧舰队一致）

## 重测发布

gh release delete {tag} --repo loongarch64-releases/logstash --yes 后重新触发。
