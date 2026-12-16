#!/bin/bash
# neo4j — 版本检测（stdout 纯数据：最新版本号，裸版本）
# 上游只发 tag 不发 GitHub Releases，从 tag 中过滤取最新
set -euo pipefail

readonly upstream_owner='neo4j'
readonly upstream_repo='neo4j'

git ls-remote --tags --refs "https://github.com/${upstream_owner}/${upstream_repo}.git" \
    | cut -d'/' -f3- \
    | cut -d'^' -f1 \
    | grep -E '^[0-9]{1,2}\.[0-9]+\.[0-9]+$' \
    | sort -V \
    | tail -n1
