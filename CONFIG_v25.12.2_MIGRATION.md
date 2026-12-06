# v24.10.4 → v25.12.2 升级配置修改明细（v3 终版）

> 本版逐条复核了前两版的所有断言，**修正了 3 处错误结论**（见第零节）。所有条目均标注源码出处，未做推断。

---

## 零、对前两版的自我修正

| 前版断言 | 实际 | 修正 |
|---|---|---|
| ❌ "新增 `CONFIG_USE_APK=y` 是必须的" | `config/Config-build.in` 中 `config USE_APK` / `default y`。`make defconfig` 会自动补上 | **不必手动加**，defconfig 自动处理。显式写入也无害 |
| ❌ "新增 `CONFIG_PACKAGE_apk-openssl=y` 是必须的" | `apk/Makefile` 中 `DEFAULT:=y if USE_APK`，由 USE_APK 联动 | **不必手动加** |
| ❌ "新增 `CONFIG_FEED_video=y` 是必须的" | `include/feeds.mk` 中 `CONFIG_FEED_$(feed)` 由 `scripts/feeds` 动态生成，`make defconfig` 会自动补 | **不必手动加** |

**真正必须手动改的只有 2 项**（第 1、2 项），其余为建议项。

---

## 一、必须修改（2 项）

### 1. 删除 `CONFIG_LINUX_6_6=y`（第 66 行）

```diff
- CONFIG_LINUX_6_6=y
```

**依据**：`target/linux/x86/Makefile` 中 `KERNEL_PATCHVER:=6.12`；`target/linux/generic/` 下为 `config-6.12`、`kernel-6.12`、`backport-6.12`、`hack-6.12`，**已无任何 6.6 文件**。

**说明**：`CONFIG_LINUX_6_6` 是构建系统按 `KERNEL_PATCHVER` 自动派生的符号，不是 Kconfig 显式定义项（`config/Config-kernel.in` 中搜不到 `LINUX_6_6`）。残留的 `=y` 会被 defconfig 丢弃，**删掉更干净**，且能确保看到正确的新值。

### 2. `CONFIG_PACKAGE_opkg=y` → `=n`（第 1644 行）

```diff
- CONFIG_PACKAGE_opkg=y
+ CONFIG_PACKAGE_opkg=n
```

**依据**：`package/system/opkg/Makefile` 中 `DEFAULT:=y if !USE_APK`。由于 25.12 的 `USE_APK` 默认 y，opkg 本不该被选中；但 `.config` 里显式写了 `=y`，**会覆盖 DEFAULT**，导致 apk 与 opkg 两套包管理器同时进镜像。

**这是唯一必须主动改的包选项**。

---

## 二、强烈建议修改（1 项）

### 3. `CONFIG_GRUB_IMAGES` 启用（第 177 行）

```diff
- # CONFIG_GRUB_IMAGES is not set
+ CONFIG_GRUB_IMAGES=y
```

**依据**：`config/Config-images.in` 中该选项 `default y`，且 `depends on TARGET_ROOTFS_EXT4FS || TARGET_ROOTFS_JFFS2 || TARGET_ROOTFS_SQUASHFS || TARGET_ROOTFS_EROFS`——你的配置有 `CONFIG_TARGET_ROOTFS_SQUASHFS=y`，依赖满足。

`target/linux/x86/image/Makefile`：

```make
IMAGES-y := rootfs.img.gz
IMAGES-$(CONFIG_GRUB_IMAGES)     += combined.img.gz
IMAGES-$(CONFIG_GRUB_EFI_IMAGES) += combined-efi.img.gz
```

**现状实测**：

| 选项 | 当前值 | 产物 |
|---|---|---|
| `CONFIG_GRUB_IMAGES` | `# ... is not set` | ❌ 无 `combined.img.gz` |
| `CONFIG_GRUB_EFI_IMAGES` | `=y` | ✅ `combined-efi.img.gz` |
| `CONFIG_TARGET_IMAGES_GZIP` | `=y` | ✅ 生效 |

**后果**：只有 UEFI 镜像。传统 BIOS 机器（多数软路由、工控机、老主板）**刷了起不来**。

**注意**：这个开关 `default y`，但你的 `.config` 显式关掉了它。`make defconfig` **不会**把它改回 y（显式值优先于 default），所以必须手动改。

---

## 三、可选增强

| 配置项 | 作用 | 依赖（均已满足） |
|---|---|---|
| `CONFIG_QCOW2_IMAGES=y` | 产出 `combined.qcow2`，Proxmox/KVM 直接用 | `depends on TARGET_x86` + `GRUB_IMAGES \|\| GRUB_EFI_IMAGES` |
| `CONFIG_ISO_IMAGES=y` | 产出 `image.iso` | 同上 |
| `CONFIG_VMDK_IMAGES=y` | VMware 用 | 同上 |
| `CONFIG_VHDX_IMAGES=y` | Hyper-V 用 | 同上 |
| `CONFIG_PACKAGE_luci-app-attendedsysupgrade=y` | 25.12 默认集成 ASU，可在线保留配置升级 | 官方 luci feed 中存在 |

> 这些选项 `default y if BUILDBOT`，你的构建非 BUILDBOT 所以默认关闭，需显式开启。

---

## 四、无需修改（自动处理）

以下项**不要手动写**，`make defconfig` 会自动处理。手动写入虽无害，但会掩盖真实情况。

| 项 | 自动结果 | 依据 |
|---|---|---|
| `CONFIG_USE_APK` | `=y` | `Config-build.in`: `default y` |
| `CONFIG_PACKAGE_apk-openssl` | `=y` | `apk/Makefile`: `DEFAULT:=y if USE_APK` |
| `CONFIG_FEED_video` | `=y` | `feeds.mk` 由 `scripts/feeds` 生成；25.12 `feeds.conf.default` 含 `src-git video` |
| `CONFIG_LINUX_6_12` | `=y` | 由 `KERNEL_PATCHVER:=6.12` 派生 |

**当前 `.config` 缺失情况实测**：

```
USE_APK                0
PACKAGE_apk-openssl    0
FEED_video             0
```

三项均缺失，但都不需要手动补——`make defconfig` 会写入。

---

## 五、luci 包核查（已逐一实测）

本地启用 21 个 `luci-app-*`，与 v25.12.2 luci feed（pinned commit `d6167ea0645cbd1327708d85f94824f42d0eb872`）比对：

**20 个确认存在，无需改动**：
arpbind、autoreboot、cloudflared、ddns-go、diskman、dockerman、filemanager、firewall、netdata、nlbwmon、package-manager、passwall、qos、rclone、samba4、smartdns、ttyd、upnp、wol、zerotier

**1 个需验证**：`luci-app-store` —— 来自第三方 istore 源，不在官方 feed。

`luci-app-package-manager` 在 25.12 仍存在（`PKG_PROVIDES:=luci-app-opkg`），**保留不动**。

### 5.1 passwall 子选项（保留，需验证）

```
CONFIG_PACKAGE_luci-app-passwall_INCLUDE_Haproxy=y
CONFIG_PACKAGE_luci-app-passwall_INCLUDE_Hysteria=y
CONFIG_PACKAGE_luci-app-passwall_INCLUDE_SingBox=y
CONFIG_PACKAGE_luci-app-passwall_INCLUDE_V2ray_Geoview=y
CONFIG_PACKAGE_luci-app-passwall_INCLUDE_Xray=y
```

这些由 passwall 自身维护。若 defconfig 后消失，说明上游改了子选项名，需重新 `make menuconfig`。

### 5.2 istore 依赖项（最大不确定性）

```
CONFIG_FEED_istore=y
CONFIG_PACKAGE_luci-app-store=y
CONFIG_PACKAGE_taskd=y
CONFIG_PACKAGE_luci-lib-taskd=y
CONFIG_PACKAGE_luci-lib-xterm=y
CONFIG_PACKAGE_script-utils=y
CONFIG_PACKAGE_coreutils-stty=y
```

`diy-part1.sh` 的 `linkease/istore;main` **未锁定 commit**，跨版本适配情况无法静态确认。

---

## 六、workflow 修改明细

### 6.1 runner 版本（必须改）

```diff
  jobs:
    build:
-     runs-on: ubuntu-22.04
+     runs-on: ubuntu-24.04
```

**依据**：GitHub 官方公告，ubuntu-22.04 于 2026-09-17 开始废弃，2027-04-17 完全移除。brownout 强制失败窗口：2027-03-23、03-30、04-06、04-13（14:00–00:00 UTC）。

**不要用 `ubuntu-latest`**：已在 2026-10-19 至 11-19 迁移到 26.04，会引入不可控变量。

### 6.2 apt 包列表（必须改）

第 46 行删除：

```
- python2.7
- libncurses5-dev
- libncursesw5-dev
```

新增：

```
+ libncurses-dev
```

**依据**：
- `python2.7`：Ubuntu 24.04 已彻底移除，`apt install python2.7` 报 `E: 无法定位软件包`。25.12 buildroot 也不需要。
- `libncurses5-dev` / `libncursesw5-dev`：24.04 中已过渡为兼容包，统一用 `libncurses-dev`。

可选删除（非构建必需，减小失败面）：`msmtp`、`upx-ucl`、`uglifyjs`

### 6.3 修复 Release 死代码（第 134 行）

```diff
        echo "release_tag=$(date +"%Y.%m.%d-%H%M")" >> $GITHUB_OUTPUT
        touch release.txt
-       [ ${UPLOAD_GOFILE} = true && ${{ steps.gofile.outputs.url }} ] && echo "🔗 [GoFile](${{ steps.gofile.outputs.url }})" >> release.txt
        echo "status=success" >> $GITHUB_OUTPUT
```

**实测验证**：该行展开为 `[ = true && ]`，bash 报 `[: missing ']'`。但因处于 `&&` 列表中，`set -e` 不退出，`status=success` 仍写入，**不阻断发布**，仅产生脏日志。

### 6.4 固定 action 版本（可复现性）

| 当前 | 建议 |
|---|---|
| `actions/checkout@main` | `actions/checkout@v4` |
| `actions/upload-artifact@main` | `actions/upload-artifact@v4` |
| `softprops/action-gh-release@master` | `softprops/action-gh-release@v2` |
| `Mattraks/delete-workflow-runs@main` | `Mattraks/delete-workflow-runs@v1` |
| `dev-drprasad/delete-older-releases@master` | `dev-drprasad/delete-older-releases@v0.3.0` |

### 6.5 仓库权限（一次性，非代码）

Settings → Actions → General → Workflow permissions → **Read and write permissions**

不设置则 `softprops/action-gh-release` 403。

---

## 七、一键应用脚本

在 Actions 的 `Load custom configuration` 之后、`make defconfig` 之前执行。

```bash
cd openwrt
cp .config .config.bak

# 1. 删除失效内核版本符号（必改）
sed -i '/^CONFIG_LINUX_6_6=y$/d' .config

# 2. 关闭 opkg（必改）
sed -i 's/^CONFIG_PACKAGE_opkg=y$/CONFIG_PACKAGE_opkg=n/' .config

# 3. 启用 legacy BIOS 镜像（强烈建议）
sed -i 's/^# CONFIG_GRUB_IMAGES is not set$/CONFIG_GRUB_IMAGES=y/' .config

# 4. 可选：虚拟机镜像格式
sed -i 's/^# CONFIG_QCOW2_IMAGES is not set$/CONFIG_QCOW2_IMAGES=y/' .config
sed -i 's/^# CONFIG_ISO_IMAGES is not set$/CONFIG_ISO_IMAGES=y/' .config

# 5. 可选：ASU
grep -q '^CONFIG_PACKAGE_luci-app-attendedsysupgrade=' .config \
  && sed -i 's/^CONFIG_PACKAGE_luci-app-attendedsysupgrade=.*/CONFIG_PACKAGE_luci-app-attendedsysupgrade=y/' .config \
  || echo 'CONFIG_PACKAGE_luci-app-attendedsysupgrade=y' >> .config

# 不要手动加 USE_APK / apk-openssl / FEED_video —— defconfig 会自动处理

make defconfig
```

---

## 八、验证

### 8.1 编译前（defconfig 后）

```bash
grep -E '^CONFIG_(LINUX_6_|USE_APK|PACKAGE_opkg|PACKAGE_apk-openssl|FEED_|GRUB_IMAGES|GRUB_EFI_IMAGES|PACKAGE_luci-app-store)' .config
```

| 检查项 | 期望 |
|---|---|
| `CONFIG_LINUX_6_12=y` | ✅ 且无 `CONFIG_LINUX_6_6` |
| `CONFIG_USE_APK=y` | ✅ 自动写入 |
| `CONFIG_PACKAGE_apk-openssl=y` | ✅ 自动写入 |
| `CONFIG_PACKAGE_opkg=n` | ✅ 或已消失 |
| `CONFIG_FEED_video=y` | ✅ 自动写入 |
| `CONFIG_GRUB_IMAGES=y` | ✅ 手动改后 |
| `CONFIG_GRUB_EFI_IMAGES=y` | ✅ 保持 |
| `CONFIG_PACKAGE_luci-app-store=y` | ⚠️ 消失则 istore 未适配 |

### 8.2 产物

`bin/targets/x86/64/` 应含：

- `immortalwrt-25.12.2-x86-64-generic-squashfs-combined.img.gz` ← legacy BIOS（**当前配置缺失**）
- `immortalwrt-25.12.2-x86-64-generic-squashfs-combined-efi.img.gz` ← UEFI
- `immortalwrt-25.12.2-x86-64-generic-rootfs.tar.gz`
- `immortalwrt-25.12.2-x86-64-generic-kernel.bin`
- `sha256sums`

### 8.3 刷机后

```bash
apk --version                 # apk 生效
opkg 2>&1 | head -1           # 应 command not found
ls /etc/apk/repositories.d/   # 软件源路径已变（原 /etc/opkg/）
uname -r                      # 应为 6.12.x
```

---

## 九、风险与回滚

| 风险 | 概率 | 应对 |
|---|---|---|
| istore 源不适配 25.12 | 高 | 编译失败则从 `diy-part1.sh` 移除 istore 源，改用 ASU |
| passwall 子选项改名 | 中 | defconfig 后检查；消失则重新 menuconfig |
| 缺 legacy BIOS 镜像 | **确定**（不改第三节就必然发生） | 启用 `CONFIG_GRUB_IMAGES=y` |
| apt 包在 24.04 缺失 | **确定**（不删 python2.7 必然失败） | 按 6.2 删除 |
| runner 升级引入工具链变化 | 中 | 固定 `ubuntu-24.04` |
| 旧 `.ipk` 第三方包作废 | 高 | 需找 `.apk` 版本 |

**回滚**：`REPO_BRANCH` 改回 `v24.10.7`（同系列最新），`.config` 无需改动。

---

## 十、当前状态

| 文件 | 状态 |
|---|---|
| `Build OpenWrt.yml` 第 21 行 | ✅ 已改为 `v25.12.2` |
| `Build OpenWrt.yml` 第 33 行 `runs-on` | ❌ 仍是 `ubuntu-22.04`，待改 |
| `Build OpenWrt.yml` 第 46 行 apt 列表 | ❌ 仍含 `python2.7`，待改 |
| `Build OpenWrt.yml` 第 134 行 | ❌ 死代码未删，待改 |
| `.config` | ❌ 未改动，按第七节脚本执行 |

workflow 的 3 处修改需你确认后我再执行。
