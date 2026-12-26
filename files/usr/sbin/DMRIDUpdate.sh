#!/bin/sh
#
# DMRIDUpdate.sh —— 更新 DMR ID 呼号库 /etc/mmdvm/DMRIds.dat
#
# 数据源（按顺序尝试，先快后全）：
#   1) https://www.bi7jta.cn/files/dmrids-and-hosts/DMRIds.dat
#      国内镜像，已是 DMRLookup 认的预制格式（ID<TAB>呼号<TAB>姓名），6~7 MB，最省事
#   2) database.radioid.net / www.radioid.net 的 user.csv
#      官方源，17 MB，多一列国家，需要自己转
#   3) ipsc2-service.xreflector.net 的预制文件（老源，经常 503，兜底）
#
# 写出去的文件统一是：ID <TAB> 呼号 <TAB> 姓名 [<TAB> 国家]
#
DMRIDFILE=/etc/mmdvm/DMRIds.dat
TMP=/tmp/dmrids.download
TMPDAT=/etc/mmdvm/DMRIds.dat.new
MIRRORS="https://www.bi7jta.cn/files/dmrids-and-hosts/DMRIds.dat"
CSVS="https://database.radioid.net/static/user.csv https://www.radioid.net/static/user.csv"
OLD="https://ipsc2-service.xreflector.net/DMRIds.dat"

# 首行形如 "1023007<TAB>VA3BOC<TAB>Hans" 就算已经是预制格式
is_ready_dat() {
	head -n 1 "$1" 2>/dev/null | grep -qE '^[0-9]+[[:space:]]'
}

mkdir -p /etc/mmdvm
rm -f "$TMPDAT"
got=0

for u in $MIRRORS; do
	if wget -q -O "$TMP" "$u" && [ -s "$TMP" ] && is_ready_dat "$TMP"; then
		cp "$TMP" "$TMPDAT"
		echo "下载成功（预制格式）：$u"
		got=1
		break
	fi
done

if [ "$got" -eq 0 ]; then
	for u in $CSVS; do
		if wget -q -O "$TMP" "$u" && [ -s "$TMP" ]; then
			awk -F',' 'NR > 1 && $1 ~ /^[0-9]+$/ {
				name = $3
				if ($4 != "") name = name " " $4
				c = $7
				gsub(/\r/, "", c)
				printf "%s\t%s\t%s\t%s\n", $1, $2, name, c
			}' "$TMP" > "$TMPDAT"
			if [ -s "$TMPDAT" ]; then
				echo "下载成功（CSV 转换）：$u"
				got=2
				break
			fi
		fi
	done
fi

if [ "$got" -eq 0 ]; then
	if wget -q -O "$TMPDAT" "$OLD" && [ -s "$TMPDAT" ] && is_ready_dat "$TMPDAT"; then
		echo "下载成功（老源兜底）：$OLD"
		got=3
	fi
fi

rm -f "$TMP"

if [ "$got" -eq 0 ]; then
	echo "!! 所有数据源都不可用，呼号库未更新" >&2
	rm -f "$TMPDAT"
	exit 1
fi

lines=$(wc -l < "$TMPDAT")
if [ "$lines" -lt 1000 ]; then
	echo "!! 下载内容只有 ${lines} 条，判定异常，放弃更新" >&2
	rm -f "$TMPDAT"
	exit 1
fi

mv "$TMPDAT" "$DMRIDFILE"
echo "呼号库已更新：${lines} 条 -> $DMRIDFILE"

# 呼号库是进程启动时读进内存的，更新后要让它们重读
/etc/init.d/mmdvmhost restart >/dev/null 2>&1
/etc/init.d/dmrid restart >/dev/null 2>&1
exit 0
