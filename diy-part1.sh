#!/bin/bash
#
# diy-part1.sh —— 在 `scripts/feeds update` 之前执行
# 作用：引入 MMDVM 软件包源码（mmdvm-op）、给源码打补丁、引入网络唤醒增强包
#
# 约定：本脚本在 openwrt/ 目录下被调用（CI 与本地脚本都一样）
#
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

MMDVM_FEED_REPO="${MMDVM_FEED_REPO:-https://github.com/fndsz/mmdvm-op.git}"
MMDVM_FEED_COMMIT="${MMDVM_FEED_COMMIT:-8ed1949664d38c45f9d356626e59b65ea0e02676}"
WOLPLUS_REPO="${WOLPLUS_REPO:-https://github.com/siwind/luci-app-wolplus.git}"
PATCH_FILE="$SCRIPT_DIR/patches/mmdvm-op.patch"

[ -d package ] || { echo "!! 当前目录不是 OpenWrt 源码根目录" >&2; exit 1; }

echo "==> 1/3 拉取 MMDVM 软件包源码（mmdvm-op）-> package/mmdvm"
rm -rf package/mmdvm
git clone "$MMDVM_FEED_REPO" package/mmdvm
# 固定到验证过的提交，保证补丁上下文稳定、构建可复现
if [ -n "$MMDVM_FEED_COMMIT" ]; then
    if git -C package/mmdvm checkout -q "$MMDVM_FEED_COMMIT" 2>/dev/null; then
        echo "    已固定到 ${MMDVM_FEED_COMMIT:0:8}"
    else
        echo "!! 无法切到固定提交 ${MMDVM_FEED_COMMIT:0:8}，改用分支最新提交（补丁可能对不上）" >&2
    fi
fi

echo "==> 2/3 应用补丁 patches/mmdvm-op.patch"
if ! git -C package/mmdvm apply --check "$PATCH_FILE"; then
    echo "!! 补丁无法干净应用，构建终止。" >&2
    echo "   上游 mmdvm-op 已变动，需要重新生成 patches/mmdvm-op.patch。" >&2
    git -C package/mmdvm apply --check -v "$PATCH_FILE" 2>&1 | grep -E 'error:|patch does not apply' | tail -10 || true
    exit 1
fi
git -C package/mmdvm apply "$PATCH_FILE"
echo "    补丁已应用：libmmdvm / mmdvm-host / mmdvm-luci / dapnet-gateway"

# 运行时修正是否一起进来了：模板兜底 + get_lh 的 pcall。
# 少一个，说明补丁版本不对（或有人手工改过），直接在构建阶段拦下来。
_VIEW=package/mmdvm/mmdvm-luci/luci-app-mmdvm/luasrc/view/mmdvm
grep -q 'local lastheard = lastheard or {}'        "$_VIEW/lh.htm"          || { echo "!! lh.htm 缺少空列表兜底，补丁版本不对" >&2; exit 1; }
grep -q 'llh.lh) or (type(llh)'                    "$_VIEW/lastheard.htm"   || { echo "!! lastheard.htm 缺少返回结构兼容" >&2; exit 1; }
grep -q 'llh.lh) or (type(llh)'                    "$_VIEW/lc.htm"          || { echo "!! lc.htm 缺少返回结构兼容" >&2; exit 1; }
grep -q 'pcall(get_lastheard)'                     package/mmdvm/mmdvm-luci/luci-app-mmdvm/root/usr/sbin/dmrid.lua || { echo "!! dmrid.lua 的 get_lh 没有 pcall" >&2; exit 1; }
echo "    运行时修正已确认（模板兜底 + get_lh pcall）"

# 补丁会给 mmdvm-host 加一个内层补丁 003-dmrlookup.patch，它只认一套源码：
# Makefile 里 PKG_SOURCE_URL 指向 lazywalker/MMDVMHost 的 81ad9f0（2022 版，DMRLookup::load
# 还是自己 fopen 读表）。一旦上游把版本挪到 g4klx 官方新代码（改用 UserDB 加载），
# 这个内层补丁就会在编译阶段失败，这里先提醒。
if [ -f package/mmdvm/mmdvm-host/patches/003-dmrlookup.patch ]; then
    if grep -q 'lazywalker/MMDVMHost' package/mmdvm/mmdvm-host/Makefile; then
        echo "    mmdvm-host 源码为 lazywalker/MMDVMHost（81ad9f0），003-dmrlookup.patch 可用"
    else
        echo "!! mmdvm-host 源码已不再是 lazywalker/MMDVMHost，003-dmrlookup.patch 很可能打不上" >&2
    fi
fi

echo "==> 3/3 拉取 luci-app-wolplus（网络唤醒增强）"
rm -rf package/luci-app-wolplus
git clone --depth 1 "$WOLPLUS_REPO" package/luci-app-wolplus

echo "==> diy-part1.sh 完成"
