#!/bin/bash
# cmake — 版本检测（stdout 纯数据：最新版本号）
# 上游 releases 取最新并去 v 前缀（与旧舰队 versions.sh 同语义，含 rc）
set -euo pipefail

gh api repos/Kitware/CMake/releases --jq '.[].tag_name' \
    | sort -rV \
    | head -n 1 \
    | sed 's:v::g' 
