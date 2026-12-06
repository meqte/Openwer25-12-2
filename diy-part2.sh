#!/bin/bash
#========================================================================================================================
# https://github.com/ophub/amlogic-s9xxx-openwrt
# Description: Automatically Build OpenWrt
# Function: Diy script (After Update feeds, Modify the default IP, hostname, theme, add/remove software packages, etc.)
# Source code repository: https://github.com/immortalwrt/immortalwrt / Branch: master
#========================================================================================================================

# ------------------------------- Main source started -------------------------------
#
# Add the default password for the 'root' user（Change the empty password to 'password'）
# sed -i 's/root:::0:99999:7:::/root:$1$V4UetPzk$CYXluq4wUazHjmCDBCqXF.::0:99999:7:::/g' package/base-files/files/etc/shadow



# Set etc/openwrt_release
# sed -i "s|DISTRIB_REVISION='.*'|DISTRIB_REVISION='R$(date +%Y.%m.%d)'|g" package/base-files/files/etc/openwrt_release
# echo "DISTRIB_SOURCECODE='JACK'" >>package/base-files/files/etc/openwrt_release

# Modify default IP（FROM 192.168.1.1 CHANGE TO 192.168.16.10）
sed -i 's/192.168.1.1/192.168.16.10/g' package/base-files/files/bin/config_generate
#
# ------------------------------- Main source ends -------------------------------

# ------------------------------- Other started -------------------------------
#
# Add luci-app-amlogic
# svn co https://github.com/ophub/luci-app-amlogic/trunk/luci-app-amlogic package/luci-app-amlogic
# echo 'src-git passwall2 https://github.com/xiaorouji/openwrt-passwall2' >>feeds.conf.default
# echo 'src-git istore https://github.com/linkease/istore' >>feeds.conf.default
# echo 'src-git istore https://github.com/linkease/istore;main' >> feeds.conf.default
# echo 'src-git istore https://github.com/linkease/istore;main' >> feeds.conf.default

# Apply patch
# git apply ../config/patches/{0001*,0002*}.patch --directory=feeds/luci

# ------------------------------- OAF integration -------------------------------
# Remove built-in OpenAppFilter packages to avoid conflicts with GitHub master version.
# Built-in: feeds/packages/net/open-app-filter provides kmod-oaf + appfilter
# Built-in: feeds/luci/applications/luci-app-appfilter provides old 6.1.4 LuCI UI
# GitHub source (added in diy-part1.sh) provides: kmod-oaf, appfilter, luci-app-oaf 7.0.3
rm -rf feeds/packages/net/open-app-filter
rm -rf feeds/luci/applications/luci-app-appfilter

# Remove stale symlinks created by the earlier "feeds install -a" step,
# otherwise they become dangling links pointing at the deleted directories.
rm -f package/feeds/packages/open-app-filter
rm -f package/feeds/luci/luci-app-appfilter

# Rebuild feed indexes (update -i = index only, no re-fetch) so the
# removed packages are dropped, then reinstall package symlinks.
./scripts/feeds update -i packages luci
./scripts/feeds install -a
#
# ------------------------------- Other ends -------------------------------
