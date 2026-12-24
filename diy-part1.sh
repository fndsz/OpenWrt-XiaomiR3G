#!/bin/bash
#
# diy-part1.sh —— 在 `scripts/feeds update` 之前执行
# 作用：引入 MMDVM 软件包源码、给源码打补丁、引入网络唤醒增强包
#
# 约定：本脚本在 openwrt/ 目录下被调用（CI 与本地脚本都一样）
#
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

MMDVM_FEED_REPO="${MMDVM_FEED_REPO:-https://github.com/fndsz/mmdvm-openwrt.git}"
MMDVM_FEED_COMMIT="${MMDVM_FEED_COMMIT:-6885eb80e0bfa78a1145af0f6e6b813a49263190}"
WOLPLUS_REPO="${WOLPLUS_REPO:-https://github.com/siwind/luci-app-wolplus.git}"
PATCH_FILE="$SCRIPT_DIR/patches/mmdvm.patch"

[ -d package ] || { echo "!! 当前目录不是 OpenWrt 源码根目录" >&2; exit 1; }

echo "==> 1/3 拉取 MMDVM 软件包源码 -> package/mmdvm"
rm -rf package/mmdvm
git clone --depth 1 "$MMDVM_FEED_REPO" package/mmdvm
# 固定到验证过的提交，保证补丁上下文稳定、构建可复现
if [ -n "$MMDVM_FEED_COMMIT" ]; then
    if git -C package/mmdvm fetch --depth 1 origin "$MMDVM_FEED_COMMIT" 2>/dev/null; then
        git -C package/mmdvm checkout -q FETCH_HEAD
        echo "    已固定到 ${MMDVM_FEED_COMMIT:0:8}"
    else
        echo "!! 无法取得固定提交 ${MMDVM_FEED_COMMIT:0:8}，改用分支最新提交（补丁可能对不上）" >&2
    fi
fi

echo "==> 2/3 应用补丁 patches/mmdvm.patch"
if ! git -C package/mmdvm apply --check "$PATCH_FILE"; then
    echo "!! 补丁无法干净应用，构建终止。" >&2
    echo "   上游 mmdvm-openwrt 已变动，需要重新生成 patches/mmdvm.patch。" >&2
    git -C package/mmdvm apply --check -v "$PATCH_FILE" || true
    exit 1
fi
git -C package/mmdvm apply "$PATCH_FILE"
echo "    补丁已应用：libmmdvm / mmdvm-host / mmdvm-luci / dapnet-gateway"

# 补丁集里的 mmdvm-host/patches/003-dmrlookup.patch 是按 2018 年版 MMDVMHost 写的
# （那时 DMRLookup::load() 还是自己 fopen 读表）；当前固定版本 f71c8ce 已经改用
# UserDB 加载，上下文不存在，留着会在编译阶段直接失败，所以这里剔除。
STALE_PATCH="package/mmdvm/mmdvm-host/patches/003-dmrlookup.patch"
if [ -f "$STALE_PATCH" ]; then
    rm -f "$STALE_PATCH"
    echo "    已剔除过期的 mmdvm-host/patches/003-dmrlookup.patch"
fi

echo "==> 3/3 拉取 luci-app-wolplus（网络唤醒增强）"
rm -rf package/luci-app-wolplus
git clone --depth 1 "$WOLPLUS_REPO" package/luci-app-wolplus

echo "==> diy-part1.sh 完成"
