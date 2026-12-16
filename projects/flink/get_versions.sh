#!/bin/bash
# flink — 版本检测（stdout 纯数据：最新版本号，release-X.Y.Z 原样）
# 上游只发 tag 不发 GitHub Releases，从 tag 中过滤取最新
set -euo pipefail

readonly upstream_owner='apache'
readonly upstream_repo='flink'

git ls-remote --tags --refs "https://github.com/${upstream_owner}/${upstream_repo}.git" \
    | cut -d'/' -f3- \
    | cut -d'^' -f1 \
    | grep -E '^release-[0-9]+\.[0-9]+\.[0-9]+$' \
    | sort -V \
    | tail -n1
