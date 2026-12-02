# 构建策略

第二阶段建议以 **ImmortalWrt v25.12.2** 为候选基线，采用 **B：官方同版 SDK + ImageBuilder**。优先复用官方基础包和 kmod，仅对确认缺失或功能不匹配的应用及用户态依赖使用同版 SDK。GitHub 托管运行器已用官方 usign 公钥核对发布清单、目标 profile、SDK 和 ImageBuilder。本阶段的外部证据及版本见 [上游调查](RESEARCH.md)。

| 方案 | 兼容性和稳定性 | 构建时间与维护 | 可复现性及采用条件 |
| --- | --- | --- | --- |
| A：官方 ImageBuilder + 现成包 | kmod 与官方 ABI 同源。需要全部应用在可认证索引中可解依赖，APK 架构相同还需要 ABI 和运行验证。现有 PassWall2 ARM APK 来自 OpenWrt snapshot SDK | 预计最快，维护量最低；无法靠重新组装改变包的编译选项 | 所有 APK、索引和验证密钥均可锁定，且 manifest 和测试通过时可采用；先做包解依赖和官方 profile 检查 |
| B：同版官方 SDK + ImageBuilder | 官方组件和 kmod 保持同源；可重编 PassWall2/翻译及缺失用户态包，按需要协调 Go 工具链和核心版本。仍需验证 LuCI、配置字段和依赖 | 预计居中；维护签名的本地仓库、必要包配方、补丁和版本固定值 | **推荐**。固定二进制、feeds、工具链、配方及规则数据；不依赖浮动外部 APK feed。适用于纯用户态的缺口 |
| C：完整源码 | 能改变内核、工具链、设备配方及默认包，也会产生自有 ABI 并承担回归责任 | 预计最慢，占用磁盘、CPU 和缓存最大；维护范围最大 | 作为回退。当官方无匹配工具、必须改变内核选项或 B 无法在官方工具链内完成必要依赖时，采用固定源码和 feeds 完整编译；自建的 kmod 与镜像同步生成 |

## 最小软件包候选清单

目标 profile 默认包作为起点。以下按功能记录必须保留的候选项；精确版本、传递依赖和包名以锁定的官方索引与 SDK 生成的 APK 元数据为准。

| 范围 | 顶层选择和关键依赖 |
| --- | --- |
| 基础与管理 | 同版 `base-files`、`procd`、`netifd`、`uci`、`fstools`、`dropbear`、`ca-bundle`、发行版 APK 客户端；`luci` 与 HTTPS 支持（检查 `luci-ssl` 的依赖及 uhttpd TLS 配置）、`luci-i18n-base-zh-cn`、`luci-theme-argon`，按索引包含其 wget 提供者、jsonfilter 等依赖 |
| 路由和 Wi-Fi | `firewall4`、`nftables`（采用索引中的 JSON 支持提供者）；`dnsmasq-full` 含 nftset，保留原生 DHCP/DNS 和按需 IPv6 组件；`kmod-ath10k-ct`、`ath10k-firmware-qca4019-ct`、`ath10k-board-qca4019`、`wpad-openssl` 及同版内核/mac80211 依赖 |
| PassWall2 | `luci-app-passwall2`、`luci-i18n-passwall2-zh-cn`、`sing-box` 和 `xray-core`；启用 nftables，包含 `chinadns-ng`、`kmod-nft-socket`、`kmod-nft-tproxy`、`kmod-nft-nat`。sing-box 保留 QUIC/uTLS；保留核心的 CA、inet-diag、netlink-diag、tun 等实际依赖 |
| 应用硬依赖 | 按 PassWall2 选定 Makefile 核对 `coreutils`、`coreutils-base64`、`coreutils-nohup`、`coreutils-timeout`、`curl`、`ip-full`、`libuci-lua`、`lua`、`luci-compat`、`luci-lib-jsonc`、`luci-lua-runtime`（见发布 APK）、`libc`、`lyaml`、`resolveip`、`tcping`、`unzip`、`geoview`、`v2ray-geoip`、`v2ray-geosite`。对比 Kconfig 选择项和生成实际依赖，不能依靠安装时猜测补包 |
| ZeroTier | `zerotier`、`luci-app-zerotier`、`luci-i18n-zerotier-zh-cn`；依赖 `kmod-tun`、ip 提供者、`libpthread`、`libstdcpp`、`libminiupnpc`、`libnatpmp`、`libatomic` 以解析结果为准。库依赖并不要求部署 UPnP 服务 |
| USB 存储 | 同版 USB 核心和目标默认 `kmod-usb-dwc3-qcom`、`kmod-usb-dwc3`、`kmod-usb3`，加入 `kmod-usb-storage`、`kmod-usb-storage-uas`、`block-mount`、`kmod-fs-ext4`、`kmod-fs-vfat`、`kmod-fs-exfat`、`kmod-fs-ntfs3` 及 SCSI/NLS 传递依赖。按实际 FAT 中文文件名测试决定编码模块；无需并行安装第二套 NTFS 驱动或文件服务器 |

关闭 PassWall2 的 iptables 后端，并审查上游默认打开的 HAProxy、SSR 客户端、Simple Obfs、V2Ray Plugin 选项，首轮不选这些可选项。普通 Shadowsocks 由双核心覆盖。只有确认目标协议需要的组合及依赖路径，才再评估单独插件。复核 ImmortalWrt 目标还默认带 `automount`、`autocore`、`luci-app-cpufreq` 等软件。先查依赖与功能，再去除非必要项或覆盖过宽的自动挂载行为，确保 `block-mount` 和电源/热管理正常。避免默认包与显式选包重复启用同类服务。[PassWall2 包定义](https://github.com/Openwrt-Passwall/openwrt-passwall2/blob/26.12.1-1/luci-app-passwall2/Makefile) · [目标默认包](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/Makefile) · [USB 模块](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/package/kernel/linux/modules/usb.mk) · [文件系统模块](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/package/kernel/linux/modules/fs.mk)

体积偏离目标时，先设置可比较的包体积和镜像预算，比较官方 full 包与同版工具链的精简变体。保留 QUIC、uTLS、目标协议和规则解析，实测通过后才去掉不使用的编译特性；规则裁剪也需要证明不影响已有规则匹配，不用裁掉必需核心来满足目标。

## 第二阶段执行顺序

1. 授权第二阶段后，从官方目标目录取得 `profiles.json`、构建信息和受信签名的校验清单。验证文件、记录 ImageBuilder/SDK 的实际 URL、SHA256 与宿主/目标架构，核对 kernel ABI 与官方 APK 源。拿不到同版且受信的工具时停止该路线，不替用其他版本二进制。
2. 在 Linux x86_64 环境先用 ImageBuilder 的 `make info` 确认 `PROFILE=p2w_r619ac-128m` 与默认包，然后在官方索引中核对候选 APK、manifest 和依赖。用同版 SDK 按需构建 PassWall2 和翻译包，优先试 [报告](RESEARCH.md#软件来源版本和构建约束) 中的同版核心及数据。对所有路径生成的核心配置做解析测试；如需升级核心，固定对应 Go 版本和依赖并复测。为新增包建立受信 APK 索引和签名，保留验证。
3. 从最小基础和完整功能各出候选 manifest，使用同一镜像工具测量体积增量。固件文件覆盖只含通用默认配置。核对预期启用服务、测试凭据扫描、APK 安装闭包、镜像元数据和 [测试计划](TEST-PLAN.md) 的离线检查。出现无法兼容的包或内核功能时按方案表决定是否转 C。
4. 测试构建可随后迁移至标准 GitHub Actions Linux 运行器。手动触发锁定构建，每月定时检查新版本与安全修复并生成独立测试版，版本更新以人工可审查的差异呈现。锁定 runner 规格、Actions 提交、SDK 或源码、feeds、APK 索引及包校验值；记录获得软件包、规则数据和公钥的来源。避免广泛写权限，构建只读，发布权限限于人工审查后的发布任务。
5. 保留固定命名的镜像、可独立安装的同版 APK（可获得时）、版本/包清单、SHA256、构建日志、构建与更新记录，区分测试版和稳定版及其授权。验证历史稳定产物可下载、可验签。对比两次干净构建的清单和哈希，记录可复现范围及差异原因。只有完整实机验收才可标记稳定版。

[ImageBuilder 的 profile、manifest、packages 和 files 入口](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/imagebuilder/files/Makefile) · [SDK 构建定义](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/sdk/Makefile)

## 构建和维护入口

Linux x86_64 推荐采用 workflow 内固定的 Ubuntu 24.04 宿主。安装 [工作流](../.github/workflows/test-firmware.yml) 的依赖，宿主需要具备非交互 sudo 以运行 ARM chroot 静态测试。两阶段工具均由官方下载目录的签名清单选择和校验。

- `scripts/build.sh --preflight` 检查官方目录、使用锁定发布公钥验证 SHA256 清单，校验 profile、feeds、SDK 和 ImageBuilder。v25.12.2 的该目录提供 usign 签名，OpenPGP 路径返回 404。下载缓存位于 `.cache/`，校验失败不会继续；修复下载路径后可再次运行。
- `scripts/build.sh` 按固定 SDK、feeds 和 PassWall2 提交构建应用及简体中文。显式构建 Lua、LuCI 两套宿主工具，仅编译 PassWall2 APK；目标运行依赖完整保留在 APK 元数据中，由 ImageBuilder 从同版签名索引解析。PassWall2 固定为 `26.8.27-1`，其 Xray 最低版本为 `26.3.27`。发布目录的签名 APK 索引实际解出 `26.10.21-r1`，已用该版本的上游 ARMv7 核心复验配置并更新固定值。sing-box 固定 `1.12.25-r1`，ZeroTier 按签名仓库实测固定 `1.16.2-r1`。应用包和索引在隔离工作区签名，构建进程退出时删除临时私钥，独立 APK 归档附本次构建的公钥，供审查和离线验签。每次构建独立签名会改变成品哈希；审核时同时比较包清单、签名公钥和内容报告。
- `config/build/` 管理版本、SHA256、feed、设备及软件包；`config/files/` 设置无个人参数的首次启动默认值。ImageBuilder 使用可验证的发布索引并保留其哈希，SDK 和官方库/内核包版本分开核验。遇到 SDK 不兼容应先核对官方工具链，网络或权限错误本身不构成改用 C 的技术证据。
- `out/firmware/`、`out/apks/`、`out/official-recovery/` 分别容纳测试固件、第三方 APK 和存在时按签名清单取得的官方救援镜像。日志、来源、验证报告和 `SHA256SUMS` 在 `out/`。ImageBuilder 不重编内核 initramfs，官方救援镜像与候选固件分开标识。
- 审查分支 `r619ac-phase2` 的推送会请求一次构建。手动和月度触发依赖 GitHub 在默认分支识别此 workflow。每月先生成更新报告，再用固定版本构建；经人审查后才修改锁。工作流只上传短期测试产物和诊断，不创建 GitHub Release。以 Actions 页面对应的运行状态判断是否已验证。

## 第二阶段构建记录

| 运行 | 观察结果与修复 |
| --- | --- |
| 本地预检 | Cloud 到 ImmortalWrt 下载域返回 403，改由 GitHub 托管运行器执行同一签名预检 |
| [签名探测](https://github.com/coolgull/R619AC-Lite/actions/runs/46849773476) | 官方目录的 OpenPGP 文件返回 404。增加官方 usign 验证，只有 OpenPGP 路径缺失才选择此格式，签名或校验无效仍终止 |
| [发布 feed 核对](https://github.com/coolgull/R619AC-Lite/actions/runs/46850004264) | 已验证签名，官方 buildinfo 未列可选 video feed。仅要求 SDK 使用的 release feeds 与锁匹配，保留官方源清单 |
| [SDK 准备](https://github.com/coolgull/R619AC-Lite/actions/runs/46850244782) | SDK 和 ImageBuilder 均已下载及校验。翻译目录改名失败，改为显式准备 LuCI BCP 47 目录 |
| [SDK 和首次组装](https://github.com/coolgull/R619AC-Lite/actions/runs/46856528817) | 精简 feed 和宿主工具构建后，SDK APK 及两种固件组装成功。严格校验发现 Xray 版本与预期不同，ARMv7 配置复验后更新锁 |
| [记录体积及包版本](https://github.com/coolgull/R619AC-Lite/actions/runs/46857904688) | 组装 sysupgrade 37,478,958 B、factory 39,059,456 B。版本校验发现 ZeroTier 版本漂移，经源码对照后更新锁。本次产物没有通过完整验证 |
| [完整清单与元数据](https://github.com/coolgull/R619AC-Lite/actions/runs/46858707891) | 235 个包、镜像哈希、Linux 6.12.103 ABI 和 UBI 校验通过。旧验证器误读兼容版本 1.1 的旧字段，现按上游选择 `new_supported_devices`，继续要求唯一目标为 128M |
| [测试候选通过](https://github.com/coolgull/R619AC-Lite/actions/runs/46872710174) | 提交 `106b04a` 通过所有静态检查并上传 [测试归档](https://github.com/coolgull/R619AC-Lite/actions/runs/46872710174/artifacts/15599378635) |

成功运行的 sysupgrade 为 **37,478,958 B（35.74 MiB）**，factory.ubi 为 **39,059,456 B（37.25 MiB）**。内核为 Linux 6.12.103，APK ABI 为 `6.12.103~998ea31d74643c416ab9780a50b0f5b0-r1`。归档包含两份镜像、经官方签名清单核对的 initramfs、PassWall2 应用及简体中文 APK、公钥、235 包 manifest、版本来源、验证报告和 `SHA256SUMS`。CI 下载时对官方输入逐项校验，上传前复核最终 SHA256。Cloud 的 GitHub 归档存储下载返回 403，交付以 Actions 发布的归档和验证结果为准。

实际软件版本为 PassWall2 `26.8.27-r1`（简体中文包 `26.8.27`）、sing-box `1.12.25-r1`、Xray `26.10.21-r1`、ZeroTier `1.16.2-r1`、LuCI ZeroTier `26.298.29275~c84adb9`、Argon `2.4.7-r20260824`、dnsmasq-full `2.93-r2`。本环境运行的更新检查确认 ImmortalWrt 稳定标签仍为 `v25.12.2`。正式发布仍需实机、迁移及恢复验收。
