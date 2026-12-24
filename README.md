# 小米 R3G（Mi Router 3G）+ MMDVM 固件工程

ImmortalWrt 21.02 底座 + MMDVM 全套软件 + 已打好的补丁，用 GitHub Actions 在线编译，产物直接刷机。

## 组成

| 上游 | 作用 |
| --- | --- |
| `fndsz/immortalwrt`（`openwrt-21.02`） | 固件底座，Lua 版 LuCI，和 mmdvm-luci 匹配 |
| `fndsz/mmdvm-openwrt` | MMDVM 软件包：MMDVMHost、YSF/P25/NXDN/DAPNET/ircDDB 客户端、mmdvm-cal、LuCI 面板 |
| `fndsz/mmdvmpatch` | 编译兼容与功能补丁（已内置到 `patches/mmdvm.patch`） |
| `siwind/luci-app-wolplus` | 网络唤醒增强页面 |

## 目录

```
.
├── .github/workflows/build-r3g-mmdvm.yml   # 在线编译（核心）
├── configs/r3g-mmdvm.config                # R3G 的 .config
├── patches/mmdvm.patch                     # 内置补丁（固定上游提交 6885eb80 验证可干净应用）
├── files/                                  # 覆盖进固件的文件：banner、MMDVM.ini、主题页脚、ttyd 等
├── diy-part1.sh                            # 拉 MMDVM 源码 + 打补丁 + 拉 wolplus
├── diy-part2.sh                            # 改默认 IP / 主机名 / 固件标识
└── scripts/build-local.sh                  # 本机或 Docker 编译
```

## 在线编译（三步）

1. 推到自己的 GitHub 仓库（**`.github` 目录必须一起上传**）：

   ```bash
   git init && git add -A && git commit -m "Mi-R3G MMDVM firmware"
   git branch -M main
   git remote add origin git@github.com:<你的账号>/<仓库名>.git
   git push -u origin main
   ```

2. 仓库 `Settings → Actions → General`：允许 Actions；`Workflow permissions` 选 **Read and write**（发布 Release 需要）。
3. `Actions → Build Mi-R3G MMDVM Firmware → Run workflow`，勾选“发布到 Release”即可。

产物位置：`Actions` 运行页底部的 **Artifacts**（`MiR3G-MMDVM_日期_序号`，保留 30 天），或 `Releases` 页。
首次编译约 **1.5–3 小时**（要下全部源码 + 编交叉工具链）；之后命中 `dl` 缓存会快不少。

触发条件：手动运行、push 到 `main`、push `v*` 标签（自动发 Release）。勾选 tmate 可以在 runner 里开远程 shell 排错。

## 固件里有什么

- 目标：`ramips/mt7621`，设备 `xiaomi_mi-router-3g`（R3G / mir3g）
- MMDVM：`mmdvm`、`mmdvm-host`、`libmmdvm`、`mmdvm-cal`、`mmdvm-luci`（面板含中文）、`ysf-clients`、`p25-clients`、`nxdn-clients`、`dapnet-gateway`、`ircddb-gateway`
- USB 串口驱动：CH341 / CP210x / FTDI / PL2303 / ACM / Option —— 接 MMDVM 板子不用再装 kmod
- 常用插件：ZeroTier、DDNS、ttyd 网页终端、wolplus 网络唤醒、ksmbd、gowebdav、turboacc、udpxy、autoreboot、wrtbwmon
- 默认地址 `http://192.168.8.1`，用户名 `root`，空密码

MMDVM 配置在 `/etc/MMDVM.ini`（模板已内置），也可以在 LuCI 的 MMDVM 菜单里改；装上板子后确认串口是 `/dev/ttyUSB0`，把 `Callsign` / `Id` 改成自己的。

## 刷机

先备份原厂固件（R3G 原厂固件允许直接 root 登录，无需密码）：

```bash
cat /proc/mtd            # 看清分区
dd if=/dev/mtd0 of=/tmp/all.bin   # 至少把 Bootloader + firmware 区备份出来
```

R3G 是 kernel1 / rootfs0 双分区布局，**第一次刷必须写这两个**：

```bash
mtd write openwrt-...-xiaomi_mi-router-3g-squashfs-kernel1.bin kernel1
mtd write openwrt-...-xiaomi_mi-router-3g-squashfs-rootfs0.bin rootfs0
nvram set flag_try_sys1_failed=1 && nvram commit && reboot
```

或者先刷 Breed（`mtd -r write breed-mt7621-xiaomi-r3g.bin Bootloader`），在 Breed 控制台刷上面两个文件，并设置环境变量 `xiaomi.r3g.bootfw = 2` 让引导走 kernel1。

之后的升级就简单了：Web 后台“备份/升级”刷 `...-sysupgrade.bin`（保留配置）。

## 补丁做了什么

`patches/mmdvm.patch` 相对 `fndsz/mmdvm-openwrt` 的最新提交（`6885eb80`）改动 14 个文件：

- **libmmdvm**：`uint32_t` → `unsigned int` 等新工具链兼容修正；`DMRLookup` / `DMRId` 重写
- **mmdvm-host**：Makefile 调整（conffiles 补 `/etc/getdmrid`、`/etc/crontabs/root`）；内层 `003-dmrlookup.patch` 已按下文剔除
- **dapnet-gateway**：新增 `patches/002-conf-type.path`，修 Conf 类型不匹配
- **mmdvm-luci**：Dashboard / Last Heard / Live Call 页面与 `dmrid.lua`（+429 行）重写，DMR ID 查询和显示更可靠

补丁在 `diy-part1.sh` 里用 `git apply --check` 预检：上游一旦变动导致对不上，构建会**直接报错终止**，不会带病继续编译。这种情况重新生成 `patches/mmdvm.patch` 即可。

两处需要知道的细节（都已在脚本里处理）：

- **`mmdvm-host/patches/003-dmrlookup.patch` 被剔除**。这个内层补丁是按 2018 年版 MMDVMHost 写的（那时 `DMRLookup::load()` 自己 `fopen` 读表），而 feed 里固定的版本是 `f71c8ce`，那套代码早就换成 `UserDB` 加载了，补丁上下文不存在，留着会在编译阶段直接失败。删掉它不影响编译，MMDVMHost 用回上游自己的 DMR ID 加载逻辑。
- **`dapnet-gateway/patches/002-conf-type.path` 不会生效**。扩展名是 `.path` 而不是 `.patch`，OpenWrt 的补丁扫描只认 `*.patch`，所以它不会被应用（原作者可能是有意如此）。真要启用就改名成 `.patch`，但没验证过。

其余 8 个包的补丁（`001-log-localtime.patch`、`002-version.patch`、`002-log-localtime.patch`、`001-makefile.patch` 等）都逐个对着各自的 `PKG_REV` 源码做过 `patch --dry-run` 核对，可以干净应用。

## 已验证 / 未验证

已实际跑过的：

- 补丁对 `fndsz/mmdvm-openwrt@6885eb80` 干净应用（14 个文件，含 `dmrid.lua` +429 行）
- 拉全 21.02 源码 + 全部 feeds + 这份 `.config`，`make defconfig` 通过：**373 个包**，MMDVM 全家桶、`CONFIG_LUCI_APP_MMDVM`、MMDVM 主题全部保留
- defconfig 只裁掉了 4 个该分支不存在的包：`luci-app-pptp-server`、`luci-app-wrtbwmon`（含 `wrtbwmon` 与中文包）、`luci-app-turboacc-mtk`、`mmdvm-crossmode`。想要这些功能得额外加软件源

没跑过的：

- 完整交叉编译（这台机器 2 核 3G，编 mt7621 工具链会直接 OOM），真实固件请在 GitHub Actions 或 8G 以上内存的机器上产出

## 常见改动

- 改默认 IP / 主机名：`diy-part2.sh`
- 加减软件包：本地 `make menuconfig` 后把生成的 `.config` 覆盖回 `configs/r3g-mmdvm.config`（工作流里的“配置体检”会核对 MMDVM 核心包是否还在）
- 换源码分支：改 workflow 里的 `REPO_BRANCH`（23.05 起是 JS 版 LuCI，mmdvm-luci 是 Lua 写的，未验证）
- 本地编译：`./scripts/build-local.sh` 或 `./scripts/build-local.sh --docker`（建议 4 核 8G 以上）

## 已知限制

- 当前构建环境只有 2 核 3G，编不动 mt7621 工具链，所以真实固件由 GitHub Actions 产出
- `luci-app-mmdvm` 由 `CONFIG_LUCI_APP_MMDVM=y` 开关控制，不是独立包名，不要按包名找
- `ircddb-gateway` 依赖 `libwxwidgets`，编译偏慢，不需要可去掉
- MMDVM 板子的固件版本、调制解调器型号要和 `MMDVM.ini` 里 `[Modem]` 段一致，否则 MMDVMHost 起不来
