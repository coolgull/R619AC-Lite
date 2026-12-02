# 上游调查

调查日期：2026-12-02。证据分为源码定义、发布资产和运行验证。已取得固定源码、第三方发布清单及一组 ARM APK 的大小。官方固件产物和端到端运行仍待验证。

## ImmortalWrt 版本、设备和产物

- Git 标签显示 25.12 系列最新正式标签为 **v25.12.2**，解引用提交 `4fc16f2985a358bd43bb522e43f05395fcbd6ed5`，源码版本字符串 `25.12.2`，版本标识 `r38135-0c4cd0f9920a`。GitHub 将标签及解引用提交的签名标为有效。本阶段未独立验证签名公钥或下载目录的产物签名。24.10 系列对照标签为 `v24.10.7`，同样含 128M 设备配方。以 25.12.2 为候选基线，24.10.7 仅作回归比较，切换版本需要重新验证依赖和刷机路径。[25.12.2 标签页](https://github.com/immortalwrt/immortalwrt/releases/tag/v25.12.2) · [版本设置](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/include/version.mk) · [24.10.7 设备配方](https://github.com/immortalwrt/immortalwrt/blob/v24.10.7/target/linux/ipq40xx/image/generic.mk)
- `ipq40xx/generic` 的 ARM Cortex-A7 NEON/VFPv4 目标采用 Linux **6.12.103**（标签源码值）。`p2w_r619ac-128m` 独立于 64M，继承 UbiFit，FIT 使用 `config@10`，NAND 擦除块 128 KiB、页 2 KiB。配方定义 `squashfs-factory.ubi`、带元数据的 `squashfs-sysupgrade.bin`，启用 initramfs 构建时可生成 `initramfs-zImage.itb`。这些是配方定义，官方目录中是否实际发布三种产物仍待证。设备树和升级风险见 [刷机安全](FLASH-SAFETY.md)。[目标参数](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/Makefile) · [内核版本](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/generic/kernel-6.12) · [UbiFit 和设备配方](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/image/generic.mk)
- 官方配置指向 [25.12.2 下载根](https://downloads.immortalwrt.org/releases/25.12.2/)，目标目录为 [ipq40xx/generic](https://downloads.immortalwrt.org/releases/25.12.2/targets/ipq40xx/generic/)。本环境对下载域及固件选择器的 CONNECT 返回 403，GitHub 标签页提供源码归档。尚未取得官方 `profiles.json`、`sha256sums`、`config.buildinfo`、`feeds.buildinfo` 或 APK 索引，因此不能给出已验证的 SDK/ImageBuilder 二进制下载地址、官方三个镜像的实际发布状态或实际 kernel ABI 值。[ImageBuilder 命名](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/imagebuilder/Makefile) · [SDK 命名](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/sdk/Makefile)
- 下载目录核对项为 `immortalwrt-imagebuilder-25.12.2-ipq40xx-generic.Linux-x86_64.tar.zst` 和 `immortalwrt-sdk-25.12.2-ipq40xx-generic_gcc-<实际版本>_musl_eabi.Linux-x86_64.tar.zst` 的命名候选。宿主为 Linux x86_64，目标包为 `arm_cortex-a7_neon-vfpv4`。以官方签名及校验清单的实际文件名为准，SDK 后缀和 GCC 版本不能仅依命名规则确定。
- `vbskycn/P2W-R619AC`（检视提交 `efc4eee32fea344bffa5be48be3c01d9b0476137`）的参考 workflow 构建浮动 `openwrt-25.12`，其配置使用 PassWall。已下载并按 GitHub 发布元数据复核该工程 2026-08-28 的 `profiles.json` 和 `version.buildinfo`，版本为 `r0-1d34e7b`，清单列出同设备的 factory、initramfs、sysupgrade；发布清单的 sysupgrade 为 72,755,756 字节（69.39 MiB）。这是另一套第三方固件，不能据此认可官方发布、兼容性或复制其 Bootloader 路线。参考快照未发现独立许可证文件，不复用其代码或配置。[参考 workflow](https://github.com/vbskycn/P2W-R619AC/blob/efc4eee32fea344bffa5be48be3c01d9b0476137/.github/workflows/R619AC-IMM25.12-IM.yml) · [发布及清单](https://github.com/vbskycn/P2W-R619AC/releases/tag/R619AC-IMM25.12-2026.08.28-1958)

## 软件来源、版本和构建约束

以下 ImmortalWrt 包版本来自标签固定 feed 配方，官方 APK 的可用性、版本和架构仍要对索引。Packages 固定于 `84bd86384928955b568988ca0e09e2c78c75173d`，LuCI 固定于 `d6167ea0645cbd1327708d85f94824f42d0eb872`。[feeds.conf.default](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/feeds.conf.default)

| 软件 | 首轮候选与证据 |
| --- | --- |
| PassWall2 | `26.12.1-1` = `73964c0cc6e7adddfa96a728515c5a7eb936dd0c`，2026-12-01 发布，GPL-3.0。具有独立应用 APK、`luci-i18n-passwall2-zh-cn` APK 及 ARMv7 包合集，源码 Makefile 明确两核心及 nftables 选项。[发布](https://github.com/Openwrt-Passwall/openwrt-passwall2/releases/tag/26.12.1-1) · [包定义](https://github.com/Openwrt-Passwall/openwrt-passwall2/blob/26.12.1-1/luci-app-passwall2/Makefile) |
| sing-box | 官方 feed 配方 `1.12.25-r1`（GPL-3.0-or-later）是首轮候选，选择 full 变体含 `with_quic`、`with_utls`，依赖 CA、inet-diag、netlink-diag 和 tun。已阅其协议源码。第三方 APK 合集实际为 `1.14.6-r1`，调查时 PassWall packages 源码前移到 `1.14.7-r1`，三者须分开记录。升级版 `1.14.7` 要求 Go 1.26.0。[官方 feed 配方](https://github.com/immortalwrt/packages/blob/84bd86384928955b568988ca0e09e2c78c75173d/net/sing-box/Makefile) · [1.12.25 协议目录](https://github.com/SagerNet/sing-box/tree/v1.12.25/protocol) · [1.14.7 发布](https://github.com/SagerNet/sing-box/releases/tag/v1.14.7) |
| Xray-core | 官方 feed 配方 `26.3.27-r1`（MPL-2.0）是首轮候选，Go 1.26。已阅其代理模块及 SplitHTTP/REALITY 传输源码。第三方 APK 合集和调查时的 PassWall packages 源码为 `26.11.9-r1`，其 `go.mod` 要求 Go 1.27，高于 v25.12.2 Packages 固定 feed 的默认 Go 1.26.8。新版须单独验证受控工具链；小版本回退也要复查安全与协议支持。[官方配方](https://github.com/immortalwrt/packages/blob/84bd86384928955b568988ca0e09e2c78c75173d/net/xray-core/Makefile) · [26.3.27 传输](https://github.com/XTLS/Xray-core/tree/v26.3.27/transport/internet) · [26.11.9 go.mod](https://github.com/XTLS/Xray-core/blob/v26.11.9/go.mod) · [固定 Go 配方](https://github.com/immortalwrt/packages/blob/84bd86384928955b568988ca0e09e2c78c75173d/lang/golang/golang1.26/Makefile) |
| ChinaDNS-NG / geoview / 数据 | 官方 feed 源码 `chinadns-ng 2025.08.09-r1`（AGPL-3.0-only）、`geoview 0.2.6-r1`（Apache-2.0）；GeoIP `202607171233-r1` 和 Geosite `20260726062913-r1` 为配方锁定值，分别来自 v2fly/geoip 和 domain-list-community，随各数据版本核对许可证及归属。验证 PassWall2 生成规则集所需 geoview CLI 参数，必要时用同版 SDK 补齐。[ChinaDNS-NG](https://github.com/immortalwrt/packages/tree/84bd86384928955b568988ca0e09e2c78c75173d/net/chinadns-ng) · [geoview](https://github.com/immortalwrt/packages/tree/84bd86384928955b568988ca0e09e2c78c75173d/net/geoview) · [规则数据配方](https://github.com/immortalwrt/packages/blob/84bd86384928955b568988ca0e09e2c78c75173d/net/v2ray-geodata/Makefile) |
| ZeroTier | 官方 feed `zerotier 1.16.0-r2`（BSL 1.1，公开分发前核对对应版本许可条件）、LuCI 应用 GPL-3.0-only，含 `zh_Hans`，由 LuCI 映射至 `zh-cn`。上游另有 `1.16.2`，不自动替换。默认样例含禁用的 `earth` 网络，且全局 `fw_allow_input=1` 可在启用服务后插入传输入站放行。项目必须移除样例并显式控制防火墙。[客户端配方及文件](https://github.com/immortalwrt/packages/tree/84bd86384928955b568988ca0e09e2c78c75173d/net/zerotier) · [LuCI 应用](https://github.com/immortalwrt/luci/tree/d6167ea0645cbd1327708d85f94824f42d0eb872/applications/luci-app-zerotier) · [上游发布](https://github.com/zerotier/ZeroTierOne/releases/tag/1.16.2) |
| Argon | 优先使用同版 LuCI feed 的 `luci-theme-argon`，配方 `2.4.7-20260824`、Apache-2.0，依赖 wget 提供者和 jsonfilter。上游 `v3.2.0` 有 APK，含额外工具及翻译处理；保留为备选。验证默认主题、内置背景与无外部联网要求。[内置配方](https://github.com/immortalwrt/luci/tree/d6167ea0645cbd1327708d85f94824f42d0eb872/themes/luci-theme-argon) · [上游 v3.2.0](https://github.com/jerrykuku/luci-theme-argon/releases/tag/v3.2.0) |

PassWall packages 参考提交为 `f28b775478a55e041d4316f9298707988fdfe6d7`，以各包 Makefile 的来源和许可为准，不能将仓库整体当作固定依赖。PassWall2、两个核心、ZeroTier 和 Argon 都有可查的正式版本或近期提交，下一阶段应复查基线的安全修复及维护状态。合规交付时按具体组件存档许可证、版权、适用的对应源码及修改记录；固件工程的许可不能替代包级审查。[PassWall packages 固定提交](https://github.com/Openwrt-Passwall/openwrt-passwall-packages/tree/f28b775478a55e041d4316f9298707988fdfe6d7)

## 协议与界面

状态为**静态源码确认**。表中选主路径以覆盖全部要求，配合上表候选核心；分项版本、手填/导入、配置生成/解析、握手和透明转发均须按 [测试计划](TEST-PLAN.md) 验证。PassWall2 的新版本页面能呈现较新核心功能，存在选项不能证明旧版核心接受相应字段。

| 需求 | 首选路径 | 核心与 LuCI 静态证据和限制 |
| --- | --- | --- |
| VLESS | Xray | 两核心有 VLESS 出站，两个 LuCI 客户端类型均列出 VLESS |
| REALITY | Xray | Xray 有 REALITY 传输，UI/生成器设置公钥、short ID 等；sing-box 备选依赖 UI 检测到 `with_utls`，测试指纹与服务端参数 |
| XTLS Vision | Xray | 两核心和 UI 有 VLESS `xtls-rprx-vision`；测试与 TLS / REALITY 的组合，不默认与 XHTTP 任意组合 |
| AnyTLS | sing-box | 核心有 AnyTLS 出站；UI 和生成器有类型，订阅解析有 `anytls`；核查 TLS 与密码字段 |
| Hysteria2 | sing-box | 核心有 Hysteria2 出站，UI 依赖 `with_quic`；新选项随版本有条件，对 1.12.25 先验证普通 Hysteria2、Salamander 和 UDP；Xray 也显示该类型，非本阶段首选 |
| TUIC | sing-box | 核心有 TUIC 出站，UI 依赖 `with_quic`；解析有 `tuic`，验证 TUIC v5、UUID、密码及 UDP |
| Shadowsocks | Xray 或 sing-box | 两核心和 UI 有 Shadowsocks，先测现代 AEAD；具体算法、2022 变体及插件组合逐项确认。无需为普通 Shadowsocks 捆绑额外独立客户端 |
| Trojan | Xray 或 sing-box | 两核心和 UI 有 Trojan，验证 TLS、SNI 及所选传输 |
| VMess | Xray 或 sing-box | 两核心和 UI 有 VMess，验证 AEAD、时间同步与所选传输 |
| XHTTP | Xray | 核心 SplitHTTP 源码，LuCI 有 XHTTP 客户端传输且生成 `xhttpSettings`，导入逻辑也选择 Xray；按服务端版本核实 mode、host/path 与 extra |

[sing-box 1.12.25 协议源码](https://github.com/SagerNet/sing-box/tree/v1.12.25/protocol) · [Xray 26.3.27 代理模块](https://github.com/XTLS/Xray-core/tree/v26.3.27/proxy) · [Xray SplitHTTP](https://github.com/XTLS/Xray-core/tree/v26.3.27/transport/internet/splithttp) · [PassWall2 客户端界面](https://github.com/Openwrt-Passwall/openwrt-passwall2/tree/26.12.1-1/luci-app-passwall2/luasrc/model/cbi/passwall2/client/type) · [JSON 生成器](https://github.com/Openwrt-Passwall/openwrt-passwall2/tree/26.12.1-1/luci-app-passwall2/luasrc/passwall2) · [订阅解析源码](https://github.com/Openwrt-Passwall/openwrt-passwall2/blob/26.12.1-1/luci-app-passwall2/root/usr/share/passwall2/subscribe.lua)

## APK、ABI 和体积

25.12.2 的构建配置默认 `USE_APK=y`，官方 v25.12.2 镜像的实际配置仍待核对。旧系统 IPK/opkg 与新系统 APK 不共用；APK 扩展名和 CPU 架构只是初筛。校验包签名、依赖、musl 和共享库符号、包名冲突以及 `kmod-*` 对 `kernel (= 版本~vermagic-r发行号)` 的精确依赖。任何 nft、无线、USB、TUN 模块均跟随目标镜像的同版内核，不能使用别版或别目标的 kmod。官方 feed 配方的 `dnsmasq-full` 支持 nftset，实包仍要检查功能标记。[APK 配置](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/config/Config-build.in) · [内核 ABI 依赖](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/include/kernel.mk) · [dnsmasq 配方](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/package/network/services/dnsmasq/Makefile)

PassWall2 发布提供 `packages_apk_arm_cortex-a7_neon-vfpv4.zip`，上游 CI 的此架构 SDK 来自 **OpenWrt ipq40xx/generic snapshots**。下载的 ZIP SHA256 `d7de6fae683f2de7041f5451b74ce837325c7503956fbab4aaecea8357775351` 与 GitHub 发布 API 的资产摘要吻合；尚未安装 APK、独立验证包签名或完成依赖解析。ZIP 内 sing-box 1.14.6 的 APK 有 20,008,427 字节，Xray 26.11.9 有 11,437,609 字节，合计 **29.99 MiB**。geoview 0.2.9 及 GeoIP、Geosite 三包合计 **10.10 MiB**。这些是特定版本已压缩的包文件大小，不是解包 ELF、目标 SquashFS、可写空间或内存测量。单独测量基础镜像、双核心与规则的增量，不能直接按 APK 大小相加预测最终镜像。[发布资产](https://github.com/Openwrt-Passwall/openwrt-passwall2/releases/tag/26.12.1-1) · [上游构建矩阵](https://github.com/Openwrt-Passwall/openwrt-passwall2/blob/26.12.1-1/.github/workflows/Auto%20compile%20with%20openwrt%20sdk.yml)

用同标签所选的 apk-tools 3.0.5 的 `adbdump` 读取了已校验下载的应用包及两核心的 APK 元数据。PassWall2 应用包标记 `noarch`，声明 19 项依赖，包括 `libc`、`luci-lua-runtime`、`luci-compat` 和规则工具，未直接声明两个核心或 nftables 后端的运行依赖。两核心标记 `arm_cortex-a7_neon-vfpv4`，均依赖 `libc`、`ca-bundle`，sing-box 还依赖 `kmod-inet-diag`、`kmod-netlink-diag`、`kmod-tun`。两者元数据的 `installed-size` 合计 **82.57 MiB**，与压缩包度量分开。安装体积、依赖名称及签名仍需到同版本软件源验证。[apk-tools 配方](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/package/system/apk/Makefile) · [PassWall2 应用发布](https://github.com/Openwrt-Passwall/openwrt-passwall2/releases/tag/26.12.1-1)

## 无线和有线

128M 共用设备树启用两路 IPQ4019 无线设备，均引用 ART 的独立校准段。平台包列表含 `kmod-ath10k-ct`、`ath10k-firmware-qca4019-ct`、`wpad-openssl`，generic 还含 `ath10k-board-qca4019`。板级网络配置选择 `lan1 lan2 lan3 lan4` 和 `wan`。netifd 及无线脚本具备原生 AP/STA 配置入口。双频工作有源码依据，同射频并发能力、监管域、校准正确性和掉线恢复仍需用 `iw phy` 与实机验证。[公共设备树](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/files-6.12/arch/arm/boot/dts/qcom/qcom-ipq4019-r619ac.dtsi) · [默认包](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/Makefile) · [板级网络](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/base-files/etc/board.d/02_network) · [无线脚本](https://github.com/immortalwrt/immortalwrt/tree/v25.12.2/package/network/config/wifi-scripts)

## 第二阶段追加验证

GitHub 托管运行器已验证 25.12.2 的官方 `sha256sums.sig`，签名算法与发布 keyring 的 usign 键 ID 为 `467a35c14d7fbc5c`。同目录的 `sha256sums.asc` 返回 404。已按签名清单核验 `profiles.json`、`config.buildinfo`、`feeds.buildinfo`、`version.buildinfo` 和以下两个工具归档。签名验证使用同版 ImmortalWrt 包定义引用的公钥及 usign 源码。官方发布的实际 packages/LuCI feed 提交与锁一致，发布清单省略了未参与该构建的 video feed。[托管验证记录](https://github.com/coolgull/R619AC-Lite/actions/runs/46850244782)

- [官方 ImageBuilder](https://downloads.immortalwrt.org/releases/25.12.2/targets/ipq40xx/generic/immortalwrt-imagebuilder-25.12.2-ipq40xx-generic.Linux-x86_64.tar.zst)
- [官方 SDK，GCC 14.3.0 / musl eabi](https://downloads.immortalwrt.org/releases/25.12.2/targets/ipq40xx/generic/immortalwrt-sdk-25.12.2-ipq40xx-generic_gcc-14.3.0_musl_eabi.Linux-x86_64.tar.zst)

实施锁定 **PassWall2 26.8.27-1**，其 Xray 生成器声明最低 `26.3.27`。第一阶段考察的 PassWall2 26.12.1-1 声明最低 `26.9.9`，与同版官方 feed 候选 Xray 26.3.27 存在冲突。已用两个官方上游版本（sing-box 1.12.25 和 Xray 26.3.27）在 x86_64 及 Cortex-A7 用户态模拟中解析同版本 PassWall2 出站生成器的八组配置，包括 AnyTLS、Hysteria2（Salamander）、TUIC、VLESS/REALITY/Vision、VLESS/XHTTP、Shadowsocks、Trojan 和 VMess。核心归档均核对发布 SHA256。此检查只覆盖配置生成和上游核心解析；镜像内的软件包、握手、LuCI 交互与实际转发分别验收。[26.8.27 生成器](https://github.com/Openwrt-Passwall/openwrt-passwall2/blob/26.8.27-1/luci-app-passwall2/luasrc/passwall2/util_xray.lua) · [26.12.1 生成器](https://github.com/Openwrt-Passwall/openwrt-passwall2/blob/26.12.1-1/luci-app-passwall2/luasrc/passwall2/util_xray.lua)


[实际镜像组装运行](https://github.com/coolgull/R619AC-Lite/actions/runs/46856528817) 完成 SDK APK 和 ImageBuilder 产物组装，随后被严格的版本清单检查拦截。签名发布仓库实际提供 Xray `26.10.21-r1`，与固定源代码调查时的版本不同。更新版本锁前，用 [Xray v26.10.21 ARMv7 上游正式资产](https://github.com/XTLS/Xray-core/releases/tag/v26.10.21) 核对 SHA256，并在 Cortex-A7 模拟中通过八组配置校验。PassWall2 在 Xray 26.7.11 起为 XHTTP 生成 `method`，旧版生成 `network`，夹具按实际核心版本检查对应字段。


[复建记录](https://github.com/coolgull/R619AC-Lite/actions/runs/46857904688) 进一步确认 `sing-box 1.12.25-r1`、`xray-core 26.10.21-r1`、`luci-app-passwall2 26.8.27-r1` 及 `zerotier 1.16.2-r1`。ZeroTier 锁随后按实际的签名索引更新。已比对 25.12 feed 的新旧包默认配置及 `zerotier-fw4`，这两处相同，项目仍清理示例网络并关闭默认传输入站放行。新包配方标明 MPL-2.0，公开再分发按上游说明继续核对 `nonfree/` 和捆绑第三方代码是否进入产物。[ZeroTier 1.16.2 许可证说明](https://github.com/zerotier/ZeroTierOne/blob/1.16.2/LICENSE.txt)
