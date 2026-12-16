#!/bin/bash
# klipper-lb — 版本检测（stdout 纯数据：最新版本号）
# 上游 releases 取最新并去 v 前缀；排除 0.4.15（旧舰队 versions.sh 同款）
set -euo pipefail

gh api repos/k3s-io/klipper-lb/releases --jq '.[].tag_name' \
    | sort -rV \
    | head -n 5 \
    | sed 's:v::g' \
    | grep -v '0.4.15' \
    | head -n 1 
