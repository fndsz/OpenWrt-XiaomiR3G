#!/bin/bash
#
# verify.sh —— 交付前的自检：补丁能不能干净应用、Lua 语法对不对、hotfix 有没有走样
#
# 用法：./scripts/verify.sh [--keep]
#   需要：git、luac（OpenWrt 的 luac 是 5.1，本机 5.3 也能查语法）
#
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO="${MMDVM_FEED_REPO:-https://github.com/fndsz/mmdvm-op.git}"
COMMIT="${MMDVM_FEED_COMMIT:-8ed1949664d38c45f9d356626e59b65ea0e02676}"
PATCH="$ROOT/patches/mmdvm-op.patch"
WORK="$(mktemp -d)"
KEEP=0
[ "${1:-}" = "--keep" ] && KEEP=1

fail=0
ok()   { echo "  [OK]   $*"; }
bad()  { echo "  [FAIL] $*"; fail=1; }

cleanup() {
	if [ "$KEEP" -eq 1 ]; then
		echo "-- 保留工作目录：$WORK"
	else
		rm -rf "$WORK"
	fi
}
trap cleanup EXIT

echo "== 1. 补丁能否干净应用 =="
[ -f "$PATCH" ] || { bad "找不到 $PATCH"; exit 1; }
git clone -q --no-checkout "$REPO" "$WORK/mmdvm" || { bad "克隆 $REPO 失败"; exit 1; }
git -C "$WORK/mmdvm" checkout -q "$COMMIT" || { bad "切到 $COMMIT 失败"; exit 1; }
if git -C "$WORK/mmdvm" apply --check "$PATCH" 2>"$WORK/apply.err"; then
	ok "补丁对 mmdvm-op@${COMMIT:0:8} 干净应用（$(grep -c '^diff --git' "$PATCH") 个文件）"
	git -C "$WORK/mmdvm" apply "$PATCH"
else
	bad "补丁应用失败："
	sed 's/^/         /' "$WORK/apply.err"
	exit 1
fi
rm -rf "$WORK/mmdvm/.git"

echo "== 2. Lua 语法 =="
if command -v luac >/dev/null 2>&1; then
	n=0
	while IFS= read -r f; do
		luac -p "$f" 2>"$WORK/luac.err" || { bad "$f"; sed 's/^/         /' "$WORK/luac.err"; }
		n=$((n + 1))
	done < <(find "$WORK/mmdvm" -name '*.lua' -type f)
	ok "$n 个 .lua 全部通过 luac -p"
else
	echo "  [SKIP] 本机没有 luac"
fi

echo "== 3. dmrid ubus 方法与模板调用是否闭环 =="
DMRID="$WORK/mmdvm/mmdvm-luci/luci-app-mmdvm/root/usr/sbin/dmrid.lua"
VIEWS="$WORK/mmdvm/mmdvm-luci/luci-app-mmdvm/luasrc/view/mmdvm"
registered="$(grep -oE '^\s+(get_[a-z_]+) = \{' "$DMRID" | grep -oE 'get_[a-z_]+' | sort -u)"
called="$(grep -rhoE 'ubus\("dmrid", "(get_[a-z_]+)"' "$VIEWS" | grep -oE 'get_[a-z_]+' | sort -u)"
missing="$(comm -13 <(echo "$registered") <(echo "$called"))"
if [ -n "$missing" ]; then
	bad "模板调用了后端没注册的方法：$(echo "$missing" | tr '\n' ' ')"
else
	ok "模板调用的方法都在 dmrid.lua 里注册（$(echo "$registered" | tr '\n' ' ')）"
fi

echo "== 4. hotfix 是否与补丁产物一致 =="
if [ -d "$ROOT/hotfix" ]; then
	while IFS= read -r rel; do
		src="$WORK/mmdvm/$rel"
		dst=""
		case "$rel" in
			mmdvm-luci/luci-app-mmdvm/luasrc/view/mmdvm/*.htm) dst="$ROOT/hotfix/usr/lib/lua/luci/view/mmdvm/$(basename "$rel")" ;;
			mmdvm-luci/luci-app-mmdvm/root/usr/sbin/dmrid.lua)   dst="$ROOT/hotfix/usr/sbin/dmrid.lua" ;;
		esac
		[ -n "$dst" ] || continue
		if cmp -s "$src" "$dst"; then
			ok "hotfix 与补丁产物一致：$(basename "$rel")"
		else
			bad "hotfix 走样：$(basename "$rel")（跑 ./scripts/make-hotfix.sh 重新生成）"
		fi
	done < <(cd "$WORK/mmdvm" && find mmdvm-luci -name '*.htm' -o -name 'dmrid.lua' | grep -E 'view/mmdvm/(lh|lc|lastheard)\.htm|usr/sbin/dmrid\.lua')
fi

echo
if [ "$fail" -eq 0 ]; then
	echo "全部通过。"
else
	echo "有项目未通过，见上面的 [FAIL]。"
fi
exit "$fail"
