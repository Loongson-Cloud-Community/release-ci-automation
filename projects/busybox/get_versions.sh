#!/bin/bash
# busybox — 版本检测（stdout 纯数据：最新版本号）
# 上游 vda-linux/busybox_mirror 只有 tag（1_38_0 形态），从 tag 中取最新
set -euo pipefail

gh api repos/vda-linux/busybox_mirror/git/matching-refs/tags --jq '.[].ref' \
    | sort -rV \
    | head -n 1 \
    | sed 's:refs/tags/::g' 
