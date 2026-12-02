# 系统设计

```mermaid
flowchart LR
  W[上游 Wi-Fi] --> S[STA / wwan]
  E[有线 WAN] --> G[Firewall4 / 路由与 NAT]
  S --> G
  G --> P[PassWall2 / 按配置选择核心]
  P --> L[LAN / 独立 AP]
  G --> L
  Z[授权的 ZeroTier 成员] --> M[仅允许的 LuCI 或 SSH 管理入口]
```

## 接入和首次配置

从有线 LAN 管理口进入 LuCI，先设置独立强密码，再创建加密 AP 和上游 STA。确保 WAN/wwan 区的入站过滤生效，有线 WAN 和 DHCP、DNS、LAN 桥接行为保留。有线和无线同时可用时配置明确且可查看的路由度量，切换策略通过测试确认。上游 STA 由 LuCI 扫描和接入，UCI 保存，netifd 和 wpad 负责关联、重连及 DHCP。双射频可优先分开承担 STA 和 AP；同射频并发受可用接口组合、上游信道及监管域约束。扫描间歇、DFS、上游换信道、同频 AP 客户端中断均需实测。

比较上游 DHCP 地址/掩码、直连路由与 LAN 前缀，包含相等和包含关系。发生重叠时在 LuCI 验收项中明确告警并引导用户修改 LAN 或上游网段；保持原管理地址和有线入口。固件包含一个 netifd hotplug 检查。在 LAN 或 WAN 防火墙区绑定的上游接口首次获址或更新 IPv4 地址时，比较主 IPv4 子网，有重叠就通过 LuCI 系统日志提示。不要用自动改地址掩盖重叠。没有实测出原生恢复缺口前不加恢复脚本；如需补充，优先使用接口事件、有限退避、去抖及日志。

## 转发、代理与 DNS

默认仅执行普通路由、地址分配和 NAT。用户配置节点后启用 PassWall2 的 nftables 后端，使其在明确选择的 LAN 流量上接管 TCP/UDP，对本机输出按需单独配置。保持一个 LAN DHCP/DNS 入口，使用带 nftset 的 `dnsmasq-full`；根据所选 PassWall2 DNS 模式决定 ChinaDNS-NG 及核心转发路径。验收 LAN DNS、直连/代理分流、故障与停用恢复；禁止重复 DHCP 服务、DNS 重定向环路或启用独立代理服务进行重复接管。

两套核心打包，PassWall2 按节点启动所需核心。单核心路径优先，组合部署只在确有节点需求时使用并单独测量资源。Xray 处理含 XHTTP 的节点，sing-box 处理 AnyTLS、TUIC、Hysteria2；其他节点按 [协议矩阵](RESEARCH.md#协议与界面) 的已验证组合选择。Xray 直接使用必要的 GeoIP/Geosite 数据，sing-box 验证 PassWall2 经 geoview 生成/管理的规则集。规则来源、版本和校验值纳入构建清单；首启不自动导入第三方订阅。

## ZeroTier 管理

默认关闭服务，清除示例网络段，不提供 ID 和身份文件。用户明确启用后本机生成唯一身份，填写网络并在控制端授权。管理接口进入独立防火墙区，默认拒绝输入及转发，仅对授权管理源地址开放实际使用的 LuCI HTTPS / SSH 端口。禁用自动宽放行、转发及伪装，保持默认路由、全局路由及 DNS 推送关闭，仅接受受控且无重叠的管理路由和地址。

在 PassWall2 的 DNS 重定向、TCP/UDP TPROXY、策略路由和本机输出链中，验证对 ZeroTier 接口、管理前缀及守护进程传输的排除。避免把管理请求、响应或控制面 UDP 送回代理。排除规则放在接管规则之前，按来源、接口、路由或实际守护进程端口最小化匹配，避免静态放行整个 WAN。核对 `ip rule`、路由和 nft 计数器，覆盖服务启动顺序、fw4 重载和 ZeroTier 重新加入。ZeroTier 推送地址若与 LAN/WAN 重叠，应提示调整管理网络，不能自动更改 LAN。

## USB 存储

用本机块设备和 `block-mount` 管理挂载，按 UUID 持久配置。支持传统 USB Mass Storage 和 UAS，核验实机接口速率、供电以及桥接芯片兼容性；机械移动硬盘应使用符合供电要求的设备。默认不打开网络共享和 extroot，也不自动读写未知介质。通过同版本内核模块支持 ext4、FAT、exFAT、NTFS，必要的中文文件名编码和权限行为用同一测试盘校验。格式化、修复和分区工具不纳入基本挂载依赖。
