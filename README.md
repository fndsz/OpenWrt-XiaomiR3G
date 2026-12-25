# 小米 R3G（Mi Router 3G）+ MMDVM 固件工程

ImmortalWrt 21.02 底座 + MMDVM 全套软件 + 已打好的补丁，用 GitHub Actions 在线编译，产物直接刷机。

**当前版本：见 `VERSION`（修正版 r8，2025-12-25）** —— 累积了换源到 `mmdvm-op`、补丁适配、`gowebdav` 编译错误、
通联记录 500 四处修正、呼号库内嵌 + bi7jta 镜像更新、手机端通联记录 7 列 + 呼号解析，详见文末「修订记录」。

## 组成

| 上游 | 作用 |
| --- | --- |
| `fndsz/immortalwrt`（`openwrt-21.02`） | 固件底座，Lua 版 LuCI，和 mmdvm-luci 匹配 |
| `fndsz/mmdvm-op` | MMDVM 软件包（比 mmdvm-openwrt 多 `mmdvm-crossmode` 跨模式转换）：MMDVMHost、YSF/P25/NXDN/DAPNET/ircDDB 客户端、mmdvm-cal、LuCI 面板 |
| `fndsz/mmdvmpatch` | 编译兼容与功能补丁（已适配成 `patches/mmdvm-op.patch` 内置） |
| `siwind/luci-app-wolplus` | 网络唤醒增强页面 |

## 目录

```
.
├── .github/workflows/build-r3g-mmdvm.yml   # 在线编译（核心）
├── configs/r3g-mmdvm.config                # R3G 的 .config
├── VERSION                                 # 本修正版版本号
├── patches/mmdvm-op.patch                  # 已适配 mmdvm-op@8ed1949 的补丁（16 个文件，含全部修正）
├── files/                                  # 覆盖进固件的文件：banner、MMDVM.ini、主题页脚、ttyd、呼号库更新脚本、rc.local 等
├── hotfix/                                 # 已刷机后不重刷固件的热修文件（见 hotfix/README.md）
├── diy-part1.sh                            # 拉 MMDVM 源码 + 打补丁 + 拉 wolplus
├── diy-part2.sh                            # 改默认 IP / 主机名 / 固件标识
└── scripts/
    ├── build-local.sh                      # 本机或 Docker 编译
    ├── verify.sh                           # 交付自检：补丁可应用 / Lua 语法 / ubus 闭环 / hotfix 一致
    └── make-hotfix.sh                      # 从「干净源码+补丁」重新生成 hotfix/，避免手工拷贝走样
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
- 跨模式：`mmdvm-crossmode` 提供 `DMR2YSF`、`YSF2DMR`、`YSF2P25` 三个转换守护进程，配置在 `/etc/DMR2YSF.ini`、`/etc/YSF2DMR.ini`、`/etc/YSF2P25.ini`
- USB 串口驱动：CH341 / CP210x / FTDI / PL2303 / ACM / Option —— 接 MMDVM 板子不用再装 kmod
- 常用插件：ZeroTier、DDNS、ttyd 网页终端、wolplus 网络唤醒、ksmbd、turboacc、udpxy、autoreboot
  （`gowebdav`、`wrtbwmon`、`pptp-server` 不在内：前者编译不过且与 MMDVM 无关，后两者这个分支没有这些包）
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

`patches/mmdvm-op.patch` 来自 `fndsz/mmdvmpatch`，已适配 `fndsz/mmdvm-op@8ed1949`，改动 16 个文件：

- **libmmdvm**：`uint32_t` → `unsigned int` 等新工具链兼容修正；`DMRLookup` / `DMRId` 重写
- **mmdvm-host**：Makefile 调整（conffiles 补 `/etc/getdmrid`、`/etc/crontabs/root`），并新增内层 `patches/003-dmrlookup.patch`
- **dapnet-gateway**：新增 `patches/002-conf-type.path`，修 Conf 类型不匹配
- **mmdvm-luci**：`dmrid.lua` 重写（+429 行，DMR ID 查询/缓存/最后听到），Dashboard、LH、Live Call、控制器、模型与样式同步调整

**换到 mmdvm-op 之后，内层 `003-dmrlookup.patch` 反而对得上了**：mmdvm-op 把 `mmdvm-host` 固定到 `lazywalker/MMDVMHost@81ad9f0`（2022 版，`DMRLookup::load()` 还是自己 `fopen` 读表），正是这个补丁的上下文。之前用 mmdvm-openwrt 时它对不上（那边是 g4klx 新代码，已改 UserDB），只能剔除。

补丁在 `diy-part1.sh` 里用 `git apply --check` 预检：上游一旦变动导致对不上，构建会**直接报错终止**，不会带病继续编译。

三处与上游取舍有关的细节：

- **`luci-app-mmdvm/luasrc/view/mmdvm/lc.htm`、`lastheard.htm` 整文件替换成补丁版**。这两页是唯一和 `dmrid.lua` 强耦合的地方：mmdvm-op 原版这两页调 `dmrid.get_by_callsign`，而补丁重写的 `dmrid.lua` 只注册 `get_callsign_by_uid` / `get_user_by_uid` / `get_lastheard`（**没有** `get_by_callsign`）。保留旧页面不会编译报错，但运行期 ubus 会取不到值，呼号/姓名/国家全显示 `_`。所以这两页必须跟补丁版一起走，接口才闭环。
- **`mmdvm.css` 只取阴影/字号那条 hunk**，末尾“补一个换行”的 hunk 跳过（mmdvm-op 本来就有换行）。
- **`dapnet-gateway/patches/002-conf-type.path` 不会生效**：扩展名是 `.path` 不是 `.patch`，OpenWrt 只扫 `*.patch`。原作者可能有意如此，真要启用改名成 `.patch`，未验证。

其余各包内层补丁（`001-log-localtime`、`002-version`、`002-log-localtime`、`001-makefile`、p25 的 `003-remove-dmrlookup` 等）都对着 mmdvm-op 里各自的 `PKG_REV` 源码做过 `patch --dry-run`，全部可干净应用。

## 已验证 / 未验证

已实际跑过的：

- 补丁对 `fndsz/mmdvm-op@8ed1949` 干净应用（16 个文件，含 `dmrid.lua` +429 行、`mmdvm.css`、`lc.htm`、`lastheard.htm`）
- `dmrid.lua` 注册的 3 个 ubus 方法与全部视图里的调用逐一比对：`dashboard.htm` / `lh.htm` / `livecall.htm` / `lc.htm` / `lastheard.htm` 调的方法都真实存在，字段（`callsign` / `target` / `mode` / `source` / `duration` / `ber` / `loss` / `timestamp`）与后端产出对得上
- `mmdvm-host` 源码核对：`lazywalker/MMDVMHost@81ad9f0`，`003-dmrlookup.patch` 可应用
- **Lua 语法**：`mmdvm-luci` 下 16 个 `.lua`（`dmrid.lua`、`controller/mmdvm/*`、`model/mmdvm.lua`、`cbi/mmdvm/*`、`ini.lua` 等）`luac -p` 全部通过
- **libmmdvm 原生编译 + 链接**：`DMRId.cpp` / `DMRLookup.cpp` / `Utils.cpp` 加 `-DOPENWRT=1` 编成 `libmmdvm.so` 成功（`luaL_newlib` 报错只出现在非 OPENWRT 分支，实际走 `luaL_register`，不影响）
- **libmmdvm 运行期冒烟**：用 Lua 5.1 加载 `.so`，`init()` 读 DMRIds 表后 `get_callsign_by_uid` / `get_user_by_uid` 都返回正确呼号与姓名国家，查不到的 UID 原样回显，说明补丁重写的查询逻辑是通的
- **mmdvm-host 原生编译 + 链接**：打完 3 个内层补丁后 `MMDVMHost`、`RemoteCommand` 都产出，0 error
- **mmdvm-crossmode 原生编译**：194 个源文件语法全通过，`DMR2YSF` / `YSF2DMR` / `YSF2P25` 三个程序均链接成功
- 拉全 21.02 源码 + 全部 feeds + 这份 `.config`，`make defconfig` 通过：**371 个包**，MMDVM 全家桶、`mmdvm-crossmode`、`CONFIG_LUCI_APP_MMDVM`、MMDVM 主题全部保留
- defconfig 只裁掉了 3 组该分支不存在的包：`luci-app-pptp-server`、`luci-app-wrtbwmon`（含 `wrtbwmon` 与中文包）、`luci-app-turboacc-mtk`。想要这些功能得额外加软件源

没跑过的：

- 完整交叉编译（这台机器 2 核 3G，编 mt7621 工具链会直接 OOM），真实固件请在 GitHub Actions 或 8G 以上内存的机器上产出。上面那些原生编译用的是本机 gcc/g++，验证的是“代码与补丁本身没写错”，不等于交叉工具链下 100% 通过
- LuCI 页面在真机上的渲染效果（模板语法错误不会导致编译失败，只会让页面出白块）
- `ircddb-gateway` + `libwxwidgets`：wx 的头文件和 `wx-config` 是 `libwxwidgets` 在自己 `Package/install` 里直接塞进 `$(STAGING_DIR)` 的（不是标准 `Build/InstallDev`），顺序上偏脆。上游仓库用同一份 `.config` 的 Actions 是绿的，所以大概率能过，但本地没法验证

## 编译错误记录

### `gowebdav` — `go17.go:71:23: undefined: Context`（已修）

```
dl/go-mod-cache/golang.org/x/net@v0.5.0/context/go17.go:71:23: undefined: Context
make[3]: *** [.../gowebdav-0.0.5/.built] Error 1
ERROR: package/feeds/packages/gowebdav failed to build.
```

`gowebdav` 是 Go 写的 WebDAV 服务（配 `luci-app-gowebdav` 用），拉的是 `golang.org/x/net@v0.5.0`。那个 `context` 包里：`go17.go`（`//go:build go1.7`）只负责包装，真正的 `Context` 类型来自 `go19.go`（`go1.9`）或 `pre_go19.go`（`!go1.9`）——两者必有一个生效，正常情况下不可能"找不到 Context"。同样这套文件用 Go 1.23 手工编是过的，说明**不是代码问题，而是 CI 上 `dl/go-mod-cache` 里那份 x/net 不完整**（工作流用 `actions/cache` 把 `openwrt/dl` 跨次恢复，上一次半截下载会一直带下来）。

处理方式：

- **已从 `.config` 里去掉 `gowebdav` / `luci-app-gowebdav` / `luci-i18n-gowebdav-zh-cn`**。它和 MMDVM 无关，纯 WebDAV 网盘，去掉后 `defconfig` 371 个包，MMDVM 全家桶一个不少
- 工作流在 `make download` 前加了一步 `rm -rf dl/go-mod-cache`，以后万一还有 Go 包，也不会被半截模块坑
- 真想要 WebDAV：可以在本地 `make menuconfig` 重新勾上，但要在 Actions 里先清掉 `dl` 缓存（Settings → Actions → Caches 删掉 `dl-*`），或者等上游把 gowebdav 换成不依赖旧 x/net 的版本

## 运行期问题记录

### 通联记录 / 首页 500：`ipairs (table expected, got nil)`（已修）

```
500 内部服务器错误
Failed to execute template 'mmdvm/dashboard' → 'mmdvm/lastheard' → 'mmdvm/lh'
[string ".../lh.htm"]:1: bad argument #1 to 'ipairs' (table expected, got nil)
```

`lh.htm` 第 20 行是 `for i, lh in ipairs(lastheard)`，`lastheard` 由上游模板从
`ubus dmrid get_lastheard` 取。只要 ubus 拿不到预期结构（守护进程没起、返回的是旧格式的裸数组、
或刚刷完还没有任何通联记录），`lastheard` 就是 `nil`，整页直接 500——这是上游模板没做兜底。

修了三处，都不依赖具体返回结构：

- `lastheard.htm` / `lc.htm`：`lastheard = llh.lh or (裸数组时直接用 llh) or {}`，`limit` 默认 25
- `lh.htm`：入口加 `lastheard = lastheard or {}`，`limit = limit or 25`
- `dmrid.lua` 的 `get_lh`：`pcall(get_lastheard)`，解析日志出错也保证回一个合法空列表，不会把守护进程带走；
  拼接 `callsign@mode` 时用 `tostring` 防字段缺失

已经刷机的不用重刷，用 `hotfix/` 里的 4 个文件 scp 覆盖再 `restart dmrid` 即可，步骤见 `hotfix/README.md`。

## 手机端通联记录（保持表格，7 列，无 ID）

版式保持上游那张红色表头表格，只做两件事：**删掉 ID 列**、**窄屏按比例分配列宽**。

```
模式        目标       呼号       源    时长   丢失   误码率
DMR Slot 1  TG 46001   BG7KLJ    NET   TX     5%     0%
DMR Slot 1  TG 46001   BG2GZN    NET   0.8    0%     0%
```

- 列集合固定为 **模式 / 呼号 / 目标 / 源 / 时长 / 丢失 / 误码率**，`ID` 列整列移除（表头、单元格、模板三处）
- 呼号列**走 `dmrid.get_user_by_uid` 解析**：上游这列写的是 `<%=lh.callsign%>`，也就是 MMDVMHost 日志里的原始 ID，所以首页黄条显示 `BG7LGG`、下面表格却是 `4600432`；本版改成先查库、查不到再用 `get_callsign_by_uid` 兜底，最后才退回 ID。目标是长数字时同样翻成呼号
- 时间、姓名、位置三列沿用上游 `auto-display` 的规则：窄屏自动隐藏，宽屏照旧显示
- 窄屏 `table-layout:fixed` + 百分比列宽（22/20/17/9/11/10/11），11px 字号允许换行，右侧不再被切掉
- 首页顶部黄条的状态行、Hoseline 允许换行，呼号单行省略号，`误码` 不再顶出屏幕
- 丢包/误码仍按阈值上色（绿正常、橙丢包≥1%、红丢包>3%）

改动文件：`lh.htm`（通联记录）、`mmdvm.css`（窄屏列宽 + 黄条换行），`lc.htm` 回到 r3 的原始表格（仪表盘样式不动）。

> r6/r6.1 试过把两页改成卡片列表，按你的要求已回滚，改用现在的「表格保持原样 + 7 列」方案。

## 呼号显示成数字怎么办

面板「通联记录」里呼号列和 ID 列一模一样、首页大号呼号也是六位数字（例如 `4615833`），
不是页面 bug——是 **DMR ID 呼号库 `/etc/mmdvm/DMRIds.dat` 不存在**，`dmrid.lua` 启动时
`mmdvm.init("/etc/mmdvm/DMRIds.dat", ...)` 什么都没读到，`get_user_by_uid` 查不到就退回 ID 本身。

上游那套取库方式已经不太靠谱：`DMRIDUpdate.sh` 从 `ipsc2-service.xreflector.net` 拉预制文件
（实测经常 503），而 `files/etc/crontabs/root` 里的定时任务又被注释掉了，所以设备上永远是空库。

这一版把库的来源和刷新都做扎实了，两个场景分别用最合适的源：

| 时机 | 数据源（按顺序，前一个失败才走下一个） | 结果 |
| --- | --- | --- |
| 编译时 | ① `database.radioid.net/static/user.csv` / `www.radioid.net`（官方 CSV，17 MB，有国家）<br>② `www.bi7jta.cn/files/dmrids-and-hosts/DMRIds.dat`（国内镜像，6.7 MB，预制格式） | 写进 `files/etc/mmdvm/DMRIds.dat` **直接编进固件**：官方源成功约 10 MB / 32 万条（4 列含国家），走镜像约 6.4 MB / 31.5 万条（3 列） |
| 开机 | — | `files/etc/rc.local`：库缺失或超过 30 天，联网 60 秒后后台跑一次更新 |
| 每天 | — | `files/etc/crontabs/root`：`18 18 * * * /usr/sbin/DMRIDUpdate.sh` |

设备端 `files/usr/sbin/DMRIDUpdate.sh` 的源顺序是**镜像优先**（国内下载快，6.7 MB 几秒），
失败再退到 radioid.net CSV 转换，最后退到老的 `ipsc2-service.xreflector.net`：

```sh
# 1) bi7jta 镜像，预制格式，下下来直接能用
https://www.bi7jta.cn/files/dmrids-and-hosts/DMRIds.dat
# 2) radioid.net 官方 CSV（database / www 两个域名），awk 转成 ID<TAB>呼号<TAB>姓名<TAB>国家
# 3) xreflector 老源（经常 503，只当兜底）
```

脚本会自动识别下载到的格式：首行是 `数字<TAB>...` 就直接用，是 `逗号` 分隔的 CSV 就转换；
条数少于 1000 视为异常放弃。更新完 `restart mmdvmhost` / `dmrid`，让进程重读库。

> 镜像的预制格式只有 3 列（ID / 呼号 / 姓名），没有国家，所以走镜像更新后页面「国家」列会空着；
> 呼号、姓名是准的。想要国家列就让它回退到 radioid.net CSV，或重新刷内置了 4 列库的固件。

已刷机想立刻见效（不用等新固件）：

```sh
scp -O hotfix/usr/sbin/DMRIDUpdate.sh root@192.168.8.1:/usr/sbin/
ssh root@192.168.8.1 "chmod +x /usr/sbin/DMRIDUpdate.sh && /usr/sbin/DMRIDUpdate.sh"
```

约十几秒后会打印「下载成功（预制格式）：https://www.bi7jta.cn/...」和「呼号库已更新：314xxx 条」，
刷新页面呼号就正常了（实测 `4615833` → `BG7OQV`、`4616363` → `BA7MPQ`、`4603235` → `BG3SIP`）。

库在内存里占 20–30 MB，R3G 128 MB 内存够用；嫌占地方可以只要自己常听的地区，改 `DMRIDUpdate.sh` 的 awk 过滤即可。

## 常见改动

- 改默认 IP / 主机名：`diy-part2.sh`
- 加减软件包：本地 `make menuconfig` 后把生成的 `.config` 覆盖回 `configs/r3g-mmdvm.config`（工作流里的“配置体检”会核对 MMDVM 核心包是否还在）
- 换源码分支：改 workflow 里的 `REPO_BRANCH`（23.05 起是 JS 版 LuCI，mmdvm-luci 是 Lua 写的，未验证）
- 换 MMDVM 源或版本：`diy-part1.sh` 顶部的 `MMDVM_FEED_REPO` / `MMDVM_FEED_COMMIT`；换了之后若提示补丁打不上，就按新源重新生成 `patches/mmdvm-op.patch`
- 本地编译：`./scripts/build-local.sh` 或 `./scripts/build-local.sh --docker`（建议 4 核 8G 以上）

## 已知限制

- 当前构建环境只有 2 核 3G，编不动 mt7621 工具链，所以真实固件由 GitHub Actions 产出
- `luci-app-mmdvm` 由 `CONFIG_LUCI_APP_MMDVM=y` 开关控制，不是独立包名，不要按包名找
- `mmdvm-host` 用的是 `lazywalker/MMDVMHost` 分支（1.3.2），比 g4klx 官方主线老一些，但补丁也只认它
- `ircddb-gateway` 依赖 `libwxwidgets`，编译偏慢，不需要可去掉
- MMDVM 板子的固件版本、调制解调器型号要和 `MMDVM.ini` 里 `[Modem]` 段一致，否则 MMDVMHost 起不来

## 修订记录

| 版本 | 内容 |
| --- | --- |
| r8（2025-12-25） | 修「表格呼号显示成数字」：上游 `lh.htm` 呼号列直接打印 `lh.callsign`（原始 UID），改为 `get_user_by_uid` 解析 + `get_callsign_by_uid` 兜底；列序按真机截图调成 模式/呼号/目标/源/时长/丢失/误码率，列宽 21/20/21/9/11/9/9 |
| r7（2025-12-25） | 通联记录保持原表格：删除 ID 列（表头/单元格/模板），窄屏 7 列按 22/20/17/9/11/10/11 比例固定列宽 + 11px 允许换行，右侧不再被切；首页黄条状态行与 Hoseline 换行；卡片方案回滚 |
| r6.1（2025-12-25，已回滚） | ① 首页顶部黄条：状态行与 Hoseline 允许换行、呼号单行省略，`误码` 不再被切掉；② 三个链接样式表的模板（dashboard/livecall/logread）加 `?v=6.1` 破缓存，改完立刻生效 |
| r6（2025-12-25，已回滚） | 手机端通联面板卡片化：`lh.htm` 从 12 列表格改为「呼号 + 模式/目标/源/时长/丢包/误码率」卡片列表，`lc.htm`（仪表盘）同样卡片化并解除竖屏隐藏，`mmdvm.css` 新增 `.mm-*` 样式；（r4/r5 的版面 clamp 方案已回滚，不留残余） |
| r3（2025-12-25） | 呼号库接入国内镜像 `www.bi7jta.cn/files/dmrids-and-hosts/DMRIds.dat`（6.7 MB / 31.5 万条，预制 3 列格式）：设备端 `DMRIDUpdate.sh` 改为「镜像优先 → radioid CSV → 老源兜底」并自动识别格式，构建期 `diy-part2.sh` 增加镜像作为官方 CSV 的兜底；README 说明 3 列无国家列的取舍 |
| r2（2025-12-25） | 呼号显示成数字：原因是 `/etc/mmdvm/DMRIds.dat` 为空（老源 503 + 定时任务被注释）。改为构建期内嵌大部库（32 万条）、开机自动补、每日刷新；重写 `DMRIDUpdate.sh` 改用 radioid.net CSV；`files/` 里多余的 `gowebdav` 配置删掉 |
| r1（2025-12-25） | 整合修正版：① MMDVM 源固定为 `fndsz/mmdvm-op@8ed1949`，补丁重做成 16 个文件的 `patches/mmdvm-op.patch`；② `lc.htm`/`lastheard.htm` 跟进补丁版 `dmrid.lua` 的接口，避免呼号姓名全变 `_`；③ 剔除 `gowebdav`（x/net v0.5.0 在 CI 上半截缓存导致 `undefined: Context`），`.config` 按 defconfig 规范化，371 个包；④ 通联记录 500 修掉：三处模板加兜底、`get_lh` 加 `pcall`、兼容新旧返回结构；⑤ 新增 `scripts/verify.sh`、`scripts/make-hotfix.sh`，`hotfix/` 由脚本生成 |

`./scripts/verify.sh` 在交付前跑一遍，输出全 `[OK]` 才算这一版是可用的。
