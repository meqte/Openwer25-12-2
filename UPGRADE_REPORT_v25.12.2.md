# ImmortalWrt v24.10.4 → v25.12.2 完整升级方案与报告

> 生成日期：2026-12-06
> 项目：`https://github.com/meqte/OpenWrt`（本地克隆：`D:/OpenWrt/meqte-OpenWrt`）
> 所有结论均基于源码实测与官方公告，标注出处。前两版清单中的 3 处错误断言已在本报告中修正。

---

## 第一部分：执行摘要

### 一句话结论

**可以升级到 v25.12.2，但不能只改 `.config`。必须同时改 workflow 的 2 处阻断项，否则编译必然失败。**

### 当前状态

| 项目 | 状态 |
|---|---|
| `REPO_BRANCH` | ✅ 已改为 `v25.12.2` |
| `runs-on` | ❌ 仍是 `ubuntu-22.04`，待改 |
| apt 列表 | ❌ 仍含 `python2.7`，待改 |
| Release 死代码 | ❌ 未删（不阻断，仅脏日志） |
| `.config` | ❌ 未改动 |
| OpenAppFilter 集成 | ❌ 未启用 |

### 必改项总览（共 6 项 + 1 项权限设置）

| # | 文件 | 位置 | 改动 | 级别 |
|---|---|---|---|---|
| 1 | `.config` | 66 行 | 删 `CONFIG_LINUX_6_6=y` | 必须 |
| 2 | `.config` | 1644 行 | `CONFIG_PACKAGE_opkg=y` → `=n` | 必须 |
| 3 | `.config` | 177 行 | `# CONFIG_GRUB_IMAGES is not set` → `=y` | 强烈建议 |
| 4 | workflow | 33 行 | `ubuntu-22.04` → `ubuntu-24.04` | 阻断 |
| 5 | workflow | 46 行 | 删 `python2.7`、`libncurses5-dev`、`libncursesw5-dev`，加 `libncurses-dev` | 阻断（与 #4 绑定） |
| 6 | workflow | 134 行 | 删 GoFile 死代码 | 可选 |
| 7 | 仓库设置 | — | Workflow permissions → Read and write | 一次性 |

---

## 第二部分：项目现状分析

### 2.1 仓库结构（仅 6 个文件）

| 文件 | 作用 |
|---|---|
| `.github/workflows/Build OpenWrt.yml` | 唯一工作流，显示名 **OpenWrt Builder**，仅 `repository_dispatch` / `workflow_dispatch` 触发 |
| `.config` | ImmortalWrt 配置，x86/64 generic，8074 行，1063 个 `=y` 项，含 istore |
| `.config--原始-不含Istore` | 少 23 个 `=y` 项（istore、taskd、压缩工具） |
| `diy-part1.sh` | 向 feeds 追加 istore 源 |
| `diy-part2.sh` | 默认 IP `192.168.1.1` → `192.168.16.10` |
| `README.md` / `LICENSE` | 说明文档（严重过时）/ MIT |

### 2.2 发现的代码问题

| 问题 | 影响 |
|---|---|
| README 声称用 Lean 源码，实际是 ImmortalWrt | 误导 |
| README 声称有 `.config-istore` / `openwrt-bianyi.yml` | 文件已重命名，不存在 |
| Release 用 `secrets.GITHUB_TOKEN`，默认只读 | 403，Release 失败 |
| 第 134 行 `UPLOAD_GOFILE` 未定义、`gofile` step 不存在 | 报 `[: missing ']'`，但在 `&&` 列表中 `set -e` 不退出，**不阻断** |
| 所有 action 用 `@main` / `@master` | 不可复现，上游变更即崩 |

GitHub API 显示该仓库 **0 次 workflow 运行、0 星、issues 已关闭**。所有问题均为静态审查结论，无真实编译日志对照。

---

## 第三部分：版本对比

### 3.1 可用版本

- **分支**：`master`、`openwrt-25.12`、`openwrt-24.10`、`openwrt-23.05`、`openwrt-21.02`、`openwrt-18.06`
- **Tag 系列**：
  - `v25.12.x`：`v25.12.2`（最新，2026-09-06）、`v25.12.1`、`v25.12.0`
  - `v24.10.x`：`v24.10.7`（2026-11-22）、`v24.10.6`、`v24.10.5`、`v24.10.4`（当前，2025-10-28）
  - `v23.05.x` / `v21.02.x`
- **24.10 已于 2026-09 EOL**

### 3.2 核心差异

| 维度 | 24.10 | 25.12 |
|---|---|---|
| 包管理器 | opkg | **apk**（`USE_APK default y`） |
| 内核 | 6.6 | **6.12.71** |
| 工具链 | gcc 13 / musl 1.2.4 | gcc 14.3 / musl 1.2.5 / binutils 2.44 |
| 核心包 | dnsmasq 2.90 / busybox 1.36 | dnsmasq 2.91 / busybox 1.37 |
| Wi-Fi 脚本 | shell | ucode |
| ASU | 手动装 | LuCI 默认集成 |
| 提交量 | — | 4700+ commits |
| 设备支持 | — | 2200+，新增 180+ |

### 3.3 为什么要升

24.10 已停止安全维护。25.12 是当前维护线。代价是 `.config` 需要迁移。

---

## 第四部分：`.config` 修改明细

### 4.1 必须修改（2 项）

**#1 删除 `CONFIG_LINUX_6_6=y`（第 66 行）**

依据：`target/linux/x86/Makefile` 中 `KERNEL_PATCHVER:=6.12`；`target/linux/generic/` 下只有 `config-6.12`、`kernel-6.12`、`backport-6.12`、`hack-6.12`。

补充查证：`CONFIG_LINUX_6_6` 是按 `KERNEL_PATCHVER` 自动派生的符号，不在 `Config-kernel.in` 中定义。

**#2 `CONFIG_PACKAGE_opkg=y` → `=n`（第 1644 行）**

依据：`opkg/Makefile` 中 `DEFAULT:=y if !USE_APK`。25.12 下 `USE_APK` 默认 y，opkg 本不该选中；但显式 `=y` 会覆盖 DEFAULT，导致 apk 与 opkg 并存。

### 4.2 强烈建议（1 项）

**#3 `CONFIG_GRUB_IMAGES=y`（第 177 行）**

依据：`config/Config-images.in` 中该选项 `default y`，依赖 `TARGET_ROOTFS_SQUASHFS`（你已启用）。`x86/image/Makefile`：

```make
IMAGES-y := rootfs.img.gz
IMAGES-$(CONFIG_GRUB_IMAGES)     += combined.img.gz
IMAGES-$(CONFIG_GRUB_EFI_IMAGES) += combined-efi.img.gz
```

现状：`GRUB_IMAGES` 被显式关闭，`GRUB_EFI_IMAGES=y`。因为显式值优先于 default，`make defconfig` **不会**改回 y。**不改的后果：产物只有 EFI 镜像，传统 BIOS 机器刷了起不来。**

### 4.3 前两版的 3 处错误断言（已修正）

| 错误断言 | 真相 |
|---|---|
| "必须新增 `CONFIG_USE_APK=y`" | `Config-build.in`: `default y`，defconfig 自动写入 |
| "必须新增 `CONFIG_PACKAGE_apk-openssl=y`" | `apk/Makefile`: `DEFAULT:=y if USE_APK` 联动 |
| "必须新增 `CONFIG_FEED_video=y`" | `feeds.mk` 由 `scripts/feeds` 动态生成 |

**教训**：写配置清单前必须查 Kconfig 的 `default` 值，不能只凭选项名推断。

### 4.4 无需手动改（自动处理）

`CONFIG_USE_APK`、`CONFIG_PACKAGE_apk-openssl`、`CONFIG_FEED_video`、`CONFIG_LINUX_6_12` —— 全部由 `make defconfig` 自动写入。当前 `.config` 中前三项确实缺失，但不需要手工补。

### 4.5 可选增强

| 配置项 | 作用 |
|---|---|
| `CONFIG_QCOW2_IMAGES=y` | Proxmox/KVM 直接用 |
| `CONFIG_ISO_IMAGES=y` | LiveCD |
| `CONFIG_VMDK_IMAGES=y` / `CONFIG_VHDX_IMAGES=y` | VMware / Hyper-V |
| `CONFIG_PACKAGE_luci-app-attendedsysupgrade=y` | 在线保留配置升级 |

这些 `default y if BUILDBOT`，当前非 BUILDBOT 所以默认关闭。

### 4.6 luci 包核查（已逐一实测）

21 个 `luci-app-*` 与 v25.12.2 luci feed（pinned `d6167ea`）比对：

- **20 个存在**，无需改动
- **1 个需验证**：`luci-app-store`（来自第三方 istore 源，未锁 commit）
- `luci-app-package-manager` 在 25.12 仍存在（`PKG_PROVIDES:=luci-app-opkg`），保留

### 4.7 istore 依赖项（最大不确定性）

```
CONFIG_FEED_istore=y
CONFIG_PACKAGE_luci-app-store=y
CONFIG_PACKAGE_taskd=y
CONFIG_PACKAGE_luci-lib-taskd=y
CONFIG_PACKAGE_luci-lib-xterm=y
CONFIG_PACKAGE_script-utils=y
CONFIG_PACKAGE_coreutils-stty=y
```

`diy-part1.sh` 的 `linkease/istore;main` 未锁 commit，跨版本适配无法静态确认。

---

## 第五部分：workflow 修改明细

### 5.1 runner 版本

```diff
- runs-on: ubuntu-22.04
+ runs-on: ubuntu-24.04
```

依据：GitHub 官方公告，ubuntu-22.04 于 2026-09-17 开始废弃，2027-04-17 移除。brownout 强制失败窗口：2027-03-23、03-30、04-06、04-13（14:00–00:00 UTC）。

**不要用 `ubuntu-latest`**：已在 2026-10-19 至 11-19 迁移到 26.04。

### 5.2 apt 列表

删除 `python2.7`（Ubuntu 24.04 已移除，`apt install` 报 `E: 无法定位软件包`）、`libncurses5-dev`、`libncursesw5-dev`，新增 `libncurses-dev`。

可选删除 `msmtp`、`upx-ucl`、`uglifyjs`。

**关键**：#5.1 和 #5.2 是绑定的。保持 22.04 则现在还能跑（只是排队变慢），python2.7 也可用；切到 24.04 必须同时删 python2.7。

### 5.3 Release 死代码

删除第 134 行。实测不阻断发布，只产生脏日志。

### 5.4 固定 action 版本

| 当前 | 建议 |
|---|---|
| `actions/checkout@main` | `actions/checkout@v4` |
| `actions/upload-artifact@main` | `actions/upload-artifact@v4` |
| `softprops/action-gh-release@master` | `softprops/action-gh-release@v2` |
| `Mattraks/delete-workflow-runs@main` | `Mattraks/delete-workflow-runs@v1` |
| `dev-drprasad/delete-older-releases@master` | `dev-drprasad/delete-older-releases@v0.3.0` |

### 5.5 仓库权限

Settings → Actions → General → Workflow permissions → **Read and write permissions**

不改则 Release 403，Artifacts 仍可下载。

---

## 第六部分：固件大小配置

### 6.1 当前值

| 配置项 | 行号 | 值 |
|---|---|---|
| `CONFIG_TARGET_KERNEL_PARTSIZE` | 196 | **32 MiB** |
| `CONFIG_TARGET_ROOTFS_PARTSIZE` | 197 | **960 MiB** |
| `CONFIG_TARGET_ROOTFS_PARTNAME` | 198 | 空（PARTUUID 自动识别） |
| `CONFIG_TARGET_SQUASHFS_BLOCK_SIZE` | 174 | 256 KiB |

### 6.2 实际固件大小

依据 `x86/image/Makefile` 的 `Build/combined`：

```
combined.img = 32MiB (kernel) + 960MiB (rootfs) + 256B ≈ 992MiB ≈ 1.04GB
```

`combined.img.gz` 会小很多，但烧录后展开为近 1GB。

### 6.3 升级影响

`Config-images.in` 默认值是 `TARGET_ROOTFS_PARTSIZE=160`（非 BUILDBOT）或 300（BUILDBOT）。你的 960 是显式值，`make defconfig` 会保留，**不会被重置**。

### 6.4 建议

- 960MB 对 493 个包 + istore + passwall 是合理的
- 小容量设备（512MB）需改 `=400` 左右，但要实测 rootfs 占用
- 大磁盘（32GB+）960MB 会浪费剩余空间，需装分区扩展插件

---

## 第七部分：OpenAppFilter 集成分析

### 7.1 结论

**可以集成到 v25.12.2，但不是开箱即用。**

### 7.2 兼容性核对

| 检查项 | 结果 |
|---|---|
| 内核 API | ✅ `nf_register_net_hooks` / `nf_hook_ops` / `nf_conntrack.h` 稳定接口，6.12 无破坏 |
| `include $(TOPDIR)/feeds/luci/luci.mk` | ✅ 路径正确 |
| `luci-compat` / `luci-lua-runtime` / `luci-lib-jsonc` | ✅ 配置中全部 `=y` |
| `luci-base` | ✅ 已启用 |
| 源码纯 Lua（19 个 .lua，无 ucode） | ⚠️ 遗留 Lua 应用，长期维护有风险 |
| `CONFIG_PACKAGE_luci-app-oaf` | ❌ 配置中不存在 |

### 7.3 关键发现

- master 分支最后提交 **2026-12-02**，活跃维护
- `appfilter` 版本 7.0.3，`luci-app-oaf` 版本 7.0-r3
- 仓库有 5 个分支，master 才是当前版本
- 仓库作者在 `088243b`（2025-12-11）主动注释掉了这个 feed，未写原因
- 旧配置里是 `luci-app-appfilter`（旧包名），当前 master 是 `luci-app-oaf`，**包名已变**
- `libsqlite3` 当前未启用，但会被自动拉取

### 7.4 集成步骤

1. `diy-part1.sh` 取消注释第 22 行：
   ```bash
   echo 'src-git OpenAppFilter https://github.com/destan19/OpenAppFilter;master' >> feeds.conf.default
   ```
2. `.config` 追加：`CONFIG_PACKAGE_luci-app-oaf=y`（**不是** `luci-app-appfilter`）
3. 不要手工改 luci.mk 或依赖列表，defconfig 会自动补齐

### 7.5 唯一编译风险

`open-app-filter/Makefile` 有 `TARGET_CFLAGS += -Werror=implicit-function-declaration`，gcc 14.3 比 gcc 13 更严格，可能编译失败。

**建议先单独验证，别跑全量编译**：

```bash
make package/luci-app-oaf/compile V=s
make package/oaf/compile V=s
make package/open-app-filter/compile V=s
```

### 7.6 License

个人免费、可二次分发；**公司使用需联系作者授权**。

---

## 第八部分：执行计划

### 阶段 1：环境层（先做）

1. workflow 第 33 行 `runs-on` → `ubuntu-24.04`
2. workflow 第 46 行 apt 列表删除 `python2.7` 等，加 `libncurses-dev`
3. workflow 第 134 行删死代码
4. action 版本固定
5. 仓库权限开 Read and write

### 阶段 2：配置层

```bash
cd openwrt
cp .config .config.bak

# 必改
sed -i '/^CONFIG_LINUX_6_6=y$/d' .config
sed -i 's/^CONFIG_PACKAGE_opkg=y$/CONFIG_PACKAGE_opkg=n/' .config

# 强烈建议
sed -i 's/^# CONFIG_GRUB_IMAGES is not set$/CONFIG_GRUB_IMAGES=y/' .config

# 可选
sed -i 's/^# CONFIG_QCOW2_IMAGES is not set$/CONFIG_QCOW2_IMAGES=y/' .config
sed -i 's/^# CONFIG_ISO_IMAGES is not set$/CONFIG_ISO_IMAGES=y/' .config

make defconfig
```

### 阶段 3：OpenAppFilter（可选，建议二次单独做）

先按第七节单独编译三个包验证，成功后再加入正式配置。

### 阶段 4：验证

见第九节。

---

## 第九部分：验证方案

### 9.1 编译前

```bash
grep -E '^CONFIG_(LINUX_6_|USE_APK|PACKAGE_opkg|PACKAGE_apk-openssl|FEED_|GRUB_IMAGES|GRUB_EFI_IMAGES|PACKAGE_luci-app-store)' .config
```

| 检查项 | 期望 |
|---|---|
| `CONFIG_LINUX_6_12=y` | ✅ 且无 `CONFIG_LINUX_6_6` |
| `CONFIG_USE_APK=y` | ✅ 自动生成 |
| `CONFIG_PACKAGE_apk-openssl=y` | ✅ 自动生成 |
| `CONFIG_PACKAGE_opkg=n` | ✅ |
| `CONFIG_FEED_video=y` | ✅ 自动生成 |
| `CONFIG_GRUB_IMAGES=y` | ✅ |
| `CONFIG_PACKAGE_luci-app-store=y` | ⚠️ 消失则 istore 未适配 |

### 9.2 产物

`bin/targets/x86/64/` 应含：

- `...-squashfs-combined.img.gz` ← legacy BIOS（**不改 #3 则缺失**）
- `...-squashfs-combined-efi.img.gz`
- `...-rootfs.tar.gz`
- `...-kernel.bin`
- `sha256sums`

### 9.3 刷机后

```bash
apk --version                      # apk 生效
opkg 2>&1 | head -1                # 应 command not found
ls /etc/apk/repositories.d/        # 软件源路径已变
uname -r                           # 应为 6.12.x
df -h /overlay                     # 可用空间应约 960MB 减去已用
```

---

## 第十部分：风险与回滚

| 风险 | 概率 | 应对 |
|---|---|---|
| istore 源不适配 25.12 | 高 | 编译失败则移除 istore 源，改用 ASU |
| passwall 子选项改名 | 中 | defconfig 后检查，消失则重新 menuconfig |
| 缺 legacy BIOS 镜像 | **确定**（不改 #3） | 启用 `CONFIG_GRUB_IMAGES=y` |
| apt 包缺失 | **确定**（不改 #5） | 删除 python2.7 |
| OAF gcc 14 编译失败 | 中 | 单独编译验证，失败则贴 `V=s` 日志 |
| runner 工具链变化 | 中 | 固定 `ubuntu-24.04` |
| 旧 `.ipk` 包作废 | 高 | 需找 `.apk` 版本 |

**回滚方案**：`REPO_BRANCH` 改回 `v24.10.7`（同系列最新），`.config` 无需改动，workflow 的 apt/runner 改动可保留。

---

## 第十一部分：不要做的事

1. 不要拿旧 `.config` 直接 `make defconfig` 就编译——会静默丢弃失效选项
2. 不要同时保留 `CONFIG_PACKAGE_opkg=y` 和 `CONFIG_USE_APK=y`
3. 不要用 `ubuntu-latest`——已迁移到 26.04
4. 不要跨 23.05 → 25.12 直接 sysupgrade
5. 不要指望旧 `.ipk` 第三方包在 apk 下可用
6. 不要手动加 `USE_APK` / `apk-openssl` / `FEED_video`——defconfig 自动处理
7. OAF 首次集成不要跑全量编译——先单独编译三个包

---

## 附录：相关文件

- `CONFIG_v25.12.2_MIGRATION.md` — `.config` 详细修改清单
- `.github/workflows/Build OpenWrt.yml` — 工作流（已改 `REPO_BRANCH`）
- `.config` — 主配置（未改动）
- `diy-part1.sh` / `diy-part2.sh` — 自定义脚本
