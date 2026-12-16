#!/bin/bash
# local-path-provisioner — 版本检测（stdout 纯数据：每行一个版本号）
# 跟踪全部 release（含 rc 预发布），按版本倒序取最新，输出裸版本号
# （与既有 release 标签一致）。GH_TOKEN/GITHUB_TOKEN 存在时带认证调用。
set -euo pipefail

readonly org='rancher'
readonly proj='local-path-provisioner'

auth=()
if [ -n "${GH_TOKEN:-${GITHUB_TOKEN:-}}" ]; then
    auth=(-H "Authorization: Bearer ${GH_TOKEN:-${GITHUB_TOKEN}}")
fi

curl -fsS "${auth[@]}" \
    "https://api.github.com/repos/${org}/${proj}/releases" \
    | jq -r '.[].tag_name' \
    | sed 's/^v//' \
    | sort -rV \
    | head -n 1
