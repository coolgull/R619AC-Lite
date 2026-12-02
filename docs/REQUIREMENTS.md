# 需求清单

## 设备与现状

| 项目 | 用户提供的信息 |
| --- | --- |
| 型号 | 竞斗云 2.0，P&W R619AC 128M，`p2w,r619ac-128m` |
| 构建目标 | `ipq40xx/generic`，`p2w_r619ac-128m`，`arm_cortex-a7_neon-vfpv4` |
| 处理器及容量 | ARMv7 四核 716 MHz，512 MB RAM，128 MiB NAND |
| 旧系统 | OpenWrt R23.3.3 by XiaoWanSM，Linux 5.4.234，SquashFS + UBIFS，opkg |
| 旧系统资源 | `/rom` 66 MiB，`/overlay` 47 MiB（已用 26.5 MiB、可用 18.1 MiB），可用运行内存约 289 MiB |
| 旧系统关键包 | PassWall 4.60-4、Xray-core 1.8.0-1、Hysteria 1.3.4-1、Firewall3、iptables 1.8.7、`wpad-openssl`、`kmod-ath10k-ct`、`ath10k-firmware-qca4019-ct` |

完整 MTD 报告见 [刷机安全](FLASH-SAFETY.md)。旧系统资源数值是参考基线，统计口径见 [测试计划](TEST-PLAN.md)。

## 必须支持

| 范围 | 要求 |
| --- | --- |
| 基座 | 较新的 ImmortalWrt 正式稳定版，优先核实 25.12；LuCI、简体中文、Argon、Dropbear、Firewall4/nftables、兼容代理的 DNS/DHCP 和完整无线认证 |
| 接入 | 扫描并连接上游 Wi-Fi；独立 AP、STA/AP 并发、2.4/5 GHz；保留有线 WAN 及 LAN；断电恢复保存的配置，上游掉线自动重连 |
| 代理 | PassWall2 及简体中文、sing-box 和 Xray-core、必要 GeoIP/Geosite/规则集及最小依赖。两个核心均打包，按节点需要启动。验证 VLESS、REALITY、XTLS Vision、AnyTLS、Hysteria2、TUIC、Shadowsocks、Trojan、VMess、XHTTP 的核心、界面和端到端行为 |
| 远程维护 | ZeroTier 客户端及兼容 LuCI 界面，有上游翻译时集成简体中文；用户主动配置后加入网络，由控制端授权，限制管理来源及服务，不桥接或开放上游内网 |
| USB | U 盘、移动硬盘识别和基本挂载、卸载与管理；评估 USB Storage、UAS、block-mount、ext4、FAT、exFAT、NTFS 的最小组合 |
| 恢复 | 优先 netifd、procd、无线管理和事件机制；仅在原生能力不足且证据明确时引入有限重试及冷却的轻量恢复 |
| 默认 | `192.168.1.1`、简体中文、Argon、有线 LAN 首次配置；无固定管理员密码、代理、ZeroTier 网络、上游 Wi-Fi、开放热点及 WAN 管理。检测或提示上游与 LAN 地址重叠，管理地址只由用户变更 |
| 安全升级 | 评估标准 sysupgrade，核对设备树、MTD、UBI、镜像元数据、旧升级脚本和启动链。禁止强制刷机、修改 Bootloader 或 ART、未经验证的底层写入、擅自操作实体路由器、直接恢复不兼容旧配置 |

禁止集成 Travelmate 及其 LuCI 插件、OpenClash、MosDNS、AdGuard Home、Lucky、FRP、DDNS、Docker、Samba、下载器、打印机服务器、网络音乐服务或其他无关插件与主题。若解析出不可避免的依赖，先给出依赖路径和用途供审查。公开仓库和固件禁止预置个人账号、密码、节点、订阅、Wi-Fi 密码、ZeroTier 网络信息及身份密钥。

## 后续交付和资源目标

后续 GitHub Actions 使用标准 Linux 运行器，支持手动触发及每月检查更新并生成测试版。固定源码、feeds、软件包与规则数据版本，生成固件，尽可能生成同版可安装的独立 APK，同时保留包版本清单、SHA256、日志、更新记录及历史稳定版本。限制 CI 权限，验证来源和产物完整性。稳定标记须通过人工审查和实机验收。

目标为 sysupgrade 镜像不超过 50 MiB、首次启动后可写空间至少 40 MiB、空闲占用低于 200 MiB，最后执行 72 小时稳定性测试。资源目标用于比较方案和优化，不因体积裁掉必需功能；只有实际测量才能报告达成。

第一阶段只提交技术调查、可行性分析和工程规范。完整编译、工作流、固件发布、实机操作和自动合并均不在本阶段。
