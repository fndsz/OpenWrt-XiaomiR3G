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

echo "==> 内嵌 DMR ID 呼号库（库里没有就会显示成数字，所以编进固件）"
DB=files/etc/mmdvm/DMRIds.dat
mkdir -p files/etc/mmdvm
if python3 - "$DB" <<'PYEOF'
import csv, sys, urllib.request

dst = sys.argv[1]

def fetch(u, timeout=180):
    with urllib.request.urlopen(u, timeout=timeout) as r:
        return r.read().decode("utf-8", "replace")

data = None
# 1) 官方 CSV：多一列国家，固件里带着更好看
for u in ("https://database.radioid.net/static/user.csv",
          "https://www.radioid.net/static/user.csv"):
    try:
        data = fetch(u)
        print("  下载成功（CSV）：%s" % u)
        break
    except Exception as e:
        print("  下载失败：%s (%s)" % (u, e))

n = 0
if data:
    with open(dst, "w", encoding="utf-8") as out:
        for row in csv.reader(data.splitlines()):
            if len(row) < 7 or not row[0].strip().isdigit():
                continue
            name = " ".join(x.strip() for x in (row[2], row[3]) if x.strip())
            out.write("%s\t%s\t%s\t%s\n" % (row[0].strip(), row[1].strip(), name, row[6].strip()))
            n += 1
else:
    # 2) 国内镜像的预制格式（ID<tab>呼号<tab>姓名，没有国家列）
    u = "https://www.bi7jta.cn/files/dmrids-and-hosts/DMRIds.dat"
    try:
        text = fetch(u, timeout=120)
        lines = [l for l in text.splitlines() if l and l[0].isdigit()]
        if lines and "\t" in lines[0]:
            with open(dst, "w", encoding="utf-8") as out:
                out.write("\n".join(lines) + "\n")
            n = len(lines)
            print("  下载成功（镜像预制格式，无国家列）：%s" % u)
    except Exception as e:
        print("  下载失败：%s (%s)" % (u, e))

print("  已写入 %d 条 -> %s" % (n, dst))
sys.exit(0 if n > 1000 else 1)
PYEOF
then
    echo "    呼号库已内嵌（$(wc -l < "$DB") 条）"
else
    echo "!! 呼号库下载失败，固件将依靠首次联网自动更新（/etc/rc.local）"
    rm -f "$DB"
fi

echo "==> 确保 init.d 脚本可执行"
[ -d files/etc/init.d ] && find files/etc/init.d -type f -exec chmod 755 {} +

echo "==> diy-part2.sh 完成"
