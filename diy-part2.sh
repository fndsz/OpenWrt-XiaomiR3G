#!/bin/bash
#
# diy-part2.sh —— 在 `.config` 与 `files/` 就位之后、`make defconfig` 之前执行
# 作用：改默认管理地址 / 主机名 / 固件标识，收紧一点体积与默认服务
#
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CG="package/base-files/files/bin/config_generate"

echo "==> 默认管理地址 192.168.1.1 -> 192.168.8.1"
sed -i 's/192\.168\.1\.1/192.168.8.1/g' "$CG"

echo "==> 主机名 -> Mi-R3G"
sed -i 's/ImmortalWrt/Mi-R3G/g' "$CG"

echo "==> 固件标识"
if [ -f files/etc/openwrt_release ]; then
    sed -i "s/^DISTRIB_DESCRIPTION=.*/DISTRIB_DESCRIPTION='ImmortalWrt Mi-R3G MMDVM'/;s/^DISTRIB_RELEASE=.*/DISTRIB_RELEASE='21.02'/" \
        files/etc/openwrt_release
fi

echo "==> 确保 init.d 脚本可执行"
[ -d files/etc/init.d ] && find files/etc/init.d -type f -exec chmod 755 {} +

echo "==> diy-part2.sh 完成"
