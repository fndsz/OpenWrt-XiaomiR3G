#!/bin/bash
#
# build-local.sh —— 本机 / 本机 Docker 编译同一套固件
# 用法：
#   ./scripts/build-local.sh              # 需要 Linux x86_64（Ubuntu/Debian 推荐），4 核 8G 以上
#   ./scripts/build-local.sh --docker     # 用 docker 跑（免装一堆依赖）
#
# 产物：./openwrt/bin/targets/ramips/mt7621/
#
set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${WORK_DIR:-$PROJECT_DIR/.build}"
REPO_URL="${REPO_URL:-https://github.com/fndsz/immortalwrt}"
REPO_BRANCH="${REPO_BRANCH:-openwrt-21.02}"
JOBS="${JOBS:-$(nproc)}"

if [ "$1" = "--docker" ]; then
    command -v docker >/dev/null || { echo "没装 docker"; exit 1; }
    mkdir -p "$WORK_DIR"
    docker run --rm -it -v "$PROJECT_DIR:/mnt/project" -v "$WORK_DIR:/workdir" \
        -e WORK_DIR=/workdir -e JOBS="$JOBS" \
        -w /workdir --user root ubuntu:22.04 bash -c '
            set -e
            export DEBIAN_FRONTEND=noninteractive
            apt-get update -qq
            apt-get install -y -qq build-essential clang flex bison g++ gawk gcc-multilib g++-multilib \
                gettext git libncurses-dev libssl-dev libelf-dev libltdl-dev libtool \
                python3 python3-distutils python3-setuptools python3-pyelftools \
                rsync unzip zlib1g-dev file wget curl swig time xxd subversion quilt \
                bc cpio pkg-config device-tree-compiler squashfs-tools qemu-utils sudo
            bash /mnt/project/scripts/build-local.sh --inner
        '
    echo "产物在 $WORK_DIR/openwrt/bin/targets/ramips/mt7621/"
    exit 0
fi

cd "$WORK_DIR"
[ -d openwrt ] || git clone --single-branch -b "$REPO_BRANCH" "$REPO_URL" openwrt

cd openwrt
bash "$PROJECT_DIR/diy-part1.sh"
./scripts/feeds update -a
./scripts/feeds install -a
rm -rf files && cp -a "$PROJECT_DIR/files" ./files
cp "$PROJECT_DIR/configs/r3g-mmdvm.config" .config
bash "$PROJECT_DIR/diy-part2.sh"

make defconfig
make download -j"$JOBS" || make download -j1
find dl -size -1024c -exec rm -f {} \;
make -j"$JOBS" || make -j1 V=s

echo "=========================================="
ls -lh bin/targets/ramips/mt7621/*.bin
echo "=========================================="
