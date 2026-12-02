# R619AC-Lite 工程规范

R619AC-Lite 为竞斗云 2.0 P&W R619AC **128M NAND** 构建精简的 ImmortalWrt 固件。目标为 `ipq40xx/generic`、`p2w_r619ac-128m`、`arm_cortex-a7_neon-vfpv4`。不要将同名 64M 设备、第三方改版或不同 NAND/Bootloader 布局视为兼容。

- 以 [完整需求](docs/REQUIREMENTS.md) 为准。基础功能包括双频 STA/AP、有线 WAN/LAN、LuCI 简体中文及 Argon、Dropbear、Firewall4/nftables、PassWall2 双核心、授权后的 ZeroTier 管理及 USB 存储。
- 默认保留有线 LAN 首次配置入口 `192.168.1.1`。不开放 WAN 管理，不启动无密码热点，不连接上游，不启用代理或加入 ZeroTier。仓库、固件、日志及发布产物禁止携带真实账号、密码、节点、订阅、Wi-Fi 凭据、ZeroTier 网络 ID、身份或签名私钥。
- 禁止集成 Travelmate、OpenClash、MosDNS、AdGuard Home、Lucky、FRP、DDNS、Docker、Samba、下载、打印或音乐服务及其他无关组件。将额外依赖追溯到软件包元数据，提交证据后再审查范围。
- 依据固定 Tag、提交、签名校验清单和包元数据区分源码支持、发布存在、构建可用及实机通过。固定工具链、feed、规则数据及外部脚本版本，保留签名和 TLS 校验。禁止混用不匹配的 kmod、APK/IPK 或以跳过校验绕过兼容问题。
- 禁止连接或操作用户实体设备，除非用户明确授权相应阶段和操作。禁止强刷、修改 Bootloader/MIBIB/ART、未经验证的底层写入及恢复不兼容的旧配置；刷机前必须通过 [安全门槛](docs/FLASH-SAFETY.md) 并确认恢复路径。
- 新增故障恢复逻辑前先验证 netifd、procd 和无线服务的原生行为。避免高频轮询、无界重试、多个 watchdog 及无条件整机重启。
- 公开 CI 使用最小权限及可信依赖。测试产物和稳定发布分开，稳定发布必须经过人工审查和实体设备验证。禁止自动合并至 `main`。
- 当前授权为第二阶段候选构建、CI 和静态验证。工作应提交到审查分支，不得自动合并、操作设备或发布稳定版。工程文档优先中文，记录证据及未验证事项。
