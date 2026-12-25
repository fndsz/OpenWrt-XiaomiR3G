#!/bin/bash
#
# make-hotfix.sh —— 从「干净源码 + 补丁」重新生成 hotfix/ 里那几个真机热修文件
#
# 用途：补丁一改，hotfix 就要跟着改。别手工拷，跑这个，保证两边永远一致。
# 用法：./scripts/make-hotfix.sh
#
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO="${MMDVM_FEED_REPO:-https://github.com/fndsz/mmdvm-op.git}"
COMMIT="${MMDVM_FEED_COMMIT:-8ed1949664d38c45f9d356626e59b65ea0e02676}"
PATCH="$ROOT/patches/mmdvm-op.patch"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "==> 克隆 $REPO @ ${COMMIT:0:8}"
git clone -q --no-checkout "$REPO" "$WORK/mmdvm"
git -C "$WORK/mmdvm" checkout -q "$COMMIT"

echo "==> 打补丁"
git -C "$WORK/mmdvm" apply "$PATCH"

SRC="$WORK/mmdvm/mmdvm-luci/luci-app-mmdvm"
DST="$ROOT/hotfix"

mkdir -p "$DST/usr/lib/lua/luci/view/mmdvm" "$DST/usr/sbin" "$DST/www/luci-static/resources"
cp "$SRC/luasrc/view/mmdvm/lh.htm"        "$DST/usr/lib/lua/luci/view/mmdvm/"
cp "$SRC/luasrc/view/mmdvm/lastheard.htm" "$DST/usr/lib/lua/luci/view/mmdvm/"
cp "$SRC/luasrc/view/mmdvm/lc.htm"        "$DST/usr/lib/lua/luci/view/mmdvm/"
cp "$SRC/luasrc/view/mmdvm/dashboard.htm" "$DST/usr/lib/lua/luci/view/mmdvm/"
cp "$SRC/luasrc/view/mmdvm/livecall.htm"  "$DST/usr/lib/lua/luci/view/mmdvm/"
cp "$SRC/luasrc/view/mmdvm/logread.htm"   "$DST/usr/lib/lua/luci/view/mmdvm/"
cp "$SRC/root/usr/sbin/dmrid.lua"         "$DST/usr/sbin/"
cp "$SRC/htdocs/luci-static/resources/mmdvm.css" "$DST/www/luci-static/resources/"

echo "==> 完成，hotfix/ 已同步："
find "$DST" -type f | sed "s|$ROOT/||"
