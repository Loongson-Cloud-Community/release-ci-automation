#!/bin/bash
# jruby 本地补丁（与旧舰队思路一致的本地调整，见 AGENTS.md）
set -euo pipefail

src="$1"

# 修 jruby-dist 的 unpack-ri-docs：上游用 ant <ftp> 从 rsync.osuosl.org 拉
# ruby3.4 ri 文档 deb，FTP 在构建网络中不可达（SocketTimeout）——换成
# deb.debian.org 的 HTTPS <get>（同一 deb，文档照常入包，产物保真）。
# deb 实名与上游 glob ruby3.4-doc_3.4.5*.deb 兼容，后续 move/ar/tar 不变。
sed -i '/<ftp action="get"/,/<\/ftp>/c\
          <get src="https://deb.debian.org/debian/pool/main/r/ruby3.4/ruby3.4-doc_3.4.5-1~exp1_all.deb" dest="${project.build.directory}/rdoc/downloads/ruby3.4-doc_3.4.5-1~exp1_all.deb" />' \
    "$src/maven/jruby-dist/pom.rb"

echo "patched: unpack-ri-docs ftp -> https"
