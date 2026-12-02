# 刷机安全

**当前结论：未确认从 XiaoWanSM R23.3.3 直接 sysupgrade 至 ImmortalWrt v25.12.2 的安全性。** 同板名只满足设备识别的一部分。现有设备运行旧第三方系统，真正执行升级的是它的升级脚本。只有完成下列核对和人工审查后，才能决定是否评估一次标准 sysupgrade。

## 设备报告与新源码对照

以下 MTD 数据由用户提供，大小与擦除块为十六进制字节值。报告没有物理偏移，且分区可能重叠。

| MTD | 大小 | 擦除块 | 旧系统名称 |
| --- | --- | --- | --- |
| mtd0 | 08000000 | 00020000 | rootfs |
| mtd1 | 00040000 | 00010000 | SBL1 |
| mtd2 | 00020000 | 00010000 | MIBIB |
| mtd3 | 00060000 | 00010000 | QSEE |
| mtd4 | 00010000 | 00010000 | CDT |
| mtd5 | 00010000 | 00010000 | DDRPARAMS |
| mtd6 | 00010000 | 00010000 | APPSBLENV |
| mtd7 | 00080000 | 00010000 | APPSBL |
| mtd8 | 00170000 | 00010000 | Bootloader |
| mtd9 | 00010000 | 00010000 | ART |
| mtd10 | 00e80000 | 00010000 | unused |

- **NAND 与启动参数。** 新 128M 设备树将 `ubi` 定义为 NAND 偏移 0、长度 `0x08000000`，追加 `ubi.mtd=ubi root=/dev/ubiblock0_1`。旧机的 `rootfs` 与总容量和擦除块吻合，已知最小 I/O、卷号和启动参数；旧设备树物理偏移和 VID/OOB 几何仍未核对。新源码还注明原厂 MIBIB 按 64MiB 设置，128M 机的实际 MIBIB 布局必须与引导链相符。仅看到 128MiB Linux 分区不能确认引导程序能识别同一布局。[128M DTS](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/files-6.12/arch/arm/boot/dts/qcom/qcom-ipq4019-r619ac-128m.dts) · [公共设备树](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/files-6.12/arch/arm/boot/dts/qcom/qcom-ipq4019-r619ac.dtsi)
- **SPI NOR。** 新设备树列出只读的 SBL1、MIBIB、QSEE、CDT、DDRPARAMS、APPSBLENV、APPSBL 及 ART，ART 为 `0x170000` 偏移、64 KiB，包含两路无线预校准数据。未列相同名称的 Bootloader 聚合分区或 unused。旧系统表的大小不能用来推断这些别名的实际偏移或设备映射；必须查运行中的设备树和 MTD 偏移。保护整段 NOR 启动链和校准数据。[公共设备树](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/files-6.12/arch/arm/boot/dts/qcom/qcom-ipq4019-r619ac.dtsi)
- **升级脚本与 UBI。** 新版对 R619AC 调用 `nand_do_upgrade`，设置 `REQUIRE_IMAGE_METADATA=1`。通用脚本默认找 `ubi`，找不到时可尝试 `rootfs`，并按 tar 内容决定 kernel MTD 或 UBI 卷的处理及重建 `kernel`、`rootfs`、`rootfs_data`。`ubinize-image.sh` 为工厂 UBI 镜像按顺序分配卷 ID；要核对 sysupgrade 之后 rootfs 是否仍为引导参数所需的卷 1，有无其他保留卷、坏块/预留 PEB 及空间不足。用户已提供旧脚本完整源码的审查结果，确认旧版也含按分区名退回 `rootfs` 的逻辑，见下文。[平台升级](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/base-files/lib/upgrade/platform.sh) · [NAND 通用升级脚本](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/package/base-files/files/lib/upgrade/nand.sh) · [UBI 镜像配方](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/scripts/ubinize-image.sh)

## 人工审查前所需的只读证据

用户补充了 `ubinfo -a`、`/proc/cmdline`、旧平台脚本行为和旧 `nand.sh` 审查结果，已记录于下。后续由用户或授权人员采集剩余只读信息并脱敏，不公开管理凭据、节点、身份、序列号和 MAC。

| 证据 | 要核实的内容 |
| --- | --- |
| `ubinfo -a`、UBI 和 MTD sysfs、启动日志节选 | 实际附着 MTD、卷名/ID/大小、LEB/PEB、坏块、保留空间、页大小/VID 偏移 |
| `/proc/cmdline`、live DT、MTD 偏移、引导日志 | 启动参数、分区介质和偏移、FIT 配置（源码为 `config@10`）、引导程序实际读取的 UBI 卷及板上 NAND/MIBIB 布局 |
| `/lib/upgrade/platform.sh`、旧版 `nand.sh`、`/sbin/sysupgrade` 相关部分 | 旧系统的镜像校验、支持设备、升级路径、目标分区、卷保留与重建行为、保留配置标志 |
| 可信新镜像与签名清单 | 匹配 128M profile、文件名和哈希；按兼容版本离线核对 `supported_devices` 或 `new_supported_devices`、兼容版本、镜像 tar 结构、FIT、UBI 参数及旧脚本解析 |
| 经确认的恢复方式 | 现场有线入口和串口/该机已有恢复能力、可用的旧镜像、设备专有数据的离线安全备份及失效后的恢复条件；没有经过验证的恢复路径时停止 |

拿到完整资料后离线比对旧 DTS 和脚本，确认只更新预期 NAND，确认可保住 Bootloader/MIBIB、ART 及已有恢复链。在用户授权且满足门槛后，验证旧 sysupgrade 的测试模式确实只读，再由授权人员验证所选 128M sysupgrade 镜像能通过正常检查。测试模式通过仅代表旧工具接受镜像。实际刷机需要独立授权和恢复条件，且应从空白配置启动并手工重录必要参数。

`factory.ubi` 和 `initramfs-zImage.itb` 对应不同入口，仅在入口和实际设备支持已经核实后评估。不能拿前者替代 sysupgrade，也不能把后者的存在当作恢复保证。禁止强刷、修改 Bootloader/MIBIB/ART、手工底层写入或恢复不兼容的旧系统配置。本阶段未连接、刷写或重启实体设备。

## 第二阶段补充证据

- 旧设备报告 UBI v1、`ubi0`、LEB 126,976 B、1,023 个总 LEB、总容量约 123.8 MiB；坏块 1、预留 PEB 19、最大擦除计数 393、最小 I/O 2,048 B。卷表为 ID 0 `kernel` 23 LEB、ID 1 `rootfs` 541 LEB、ID 2 `rootfs_data` 436 LEB，均为动态卷且状态正常。三个卷共 1,000 LEB，是候选镜像容量筛查的参考值；实际可写空间还受 UBI 开销、坏块及环境变量 `rootfs_data_max` 限制。
- 旧命令行为 `ubi.mtd=rootfs root=mtd:ubi_rootfs rootfstype=squashfs rootwait root=/dev/ubiblock0_1 rootfstype=squashfs`。新旧系统都指向 UBI 设备 0 的卷 1 作为最终块设备，NAND 标签不同。核对引导器传入的旧参数及新 DT 的追加顺序，排除重复 `ubi.mtd` 造成的附着或卷号偏移。
- 旧 `platform.sh` 要求镜像元数据，但其 `platform_check_image()` 直接返回 0，R619AC 128M 调用 `nand_do_upgrade`，未重写 `CI_UBIPART`。用户提供的旧 `nand.sh` 审查结论确认 `CI_KERNPART=kernel`、`CI_ROOTPART=rootfs`，`CI_UBIPART` 初值 `ubi`，找不到该 MTD 时改查 `rootfs`。因此**分区名称回退已确认**，仍需解析候选包的元数据、tar 目录与实际卷重建结果。
- 旧脚本按 FIT、UBI、UBIFS、TAR 分流。标准候选预期进入 TAR 路径。用户所列旧 MTD 中没有名为 `kernel` 的独立分区，与旧升级脚本走 UBI kernel 卷路径的设计相符。该路径删除并重建 `kernel`、`rootfs`、`rootfs_data`，按新数据大小分配；旧 kernel 的 2.7 MiB 不是分配上限。旧 `nand_upgrade_tar()` 未检查全部关键返回值，成功提示不构成写入验证。源码与候选文件的差异检查应比较分流、容量、挂载、数据写入和故障如何传递。
- OpenWrt 最初适配提交明确将 `rootfs` 重命名为 `ubi`，定义 128M 变体从 NAND 偏移 0 开始，且说明原厂引导常按 64 MiB 配置。现设备已能用 Linux 访问 128 MiB 并不证明 U-Boot 也能读取超过 64 MiB 边界的 PEB；仍需旧 live DT 或等价物核对物理偏移，配合引导日志、只读环境和实际 MIBIB 解析确认。提交中提及的修改 MIBIB 路线不适用于本项目。[OpenWrt 最初适配](https://github.com/openwrt/openwrt/commit/12d33d388c52565803a746586426bed3d3fcc941)
- v25.12.2 新源码使用 `config@10`、`fit none` 封装自解压的 ARM zImage，源码默认装载地址为 `0x80208000`；FIT 的 `compression=none` 描述外层压缩。候选验证会读取 FIT 的配置、压缩标记、DTB、内核和根文件系统大小，以及 factory UBI 卷表。旧 kernel FIT、引导器读取限制、装载地址、内存窗口和设备的真实引导链尚未验证；需要旧 kernel FIT 和串口启动记录才能逐项比较。读取 `rootfs_data_max` 前还需确认当前固件的环境只读映射确实对应现有 `APPSBLENV`。

可靠的回退需要先确认当前板上已有恢复入口（串口、RAM 引导或现有救援机制）、可验证的原固件及设备专用数据的离线备份。官方 initramfs 若存在，仅作为另行验证的 RAM 救援候选；应先验证引导器能识别 FIT、可用 RAM、地址范围和有线访问，再确定无需写入 NOR 即可恢复到受信旧系统。仅当旧升级入口、启动与回退证据齐备，才可由授权人员考虑标准 sysupgrade 路径；本阶段只做离线验证。


作为工具验证，用 `dumpimage` 和 `fdtget` 对 [同设备的第三方参考镜像](https://github.com/vbskycn/P2W-R619AC/releases/tag/R619AC-IMM25.12-2026.08.28-1958) 进行了离线检查，FIT 默认 `config@10`、外层压缩标记为 none、装载和入口均为 `0x80208000`，内含 DTB 显示 `ubi` 从 NAND 偏移 0 起长 `0x08000000`。参考数据验证了解析方法，与本项目候选和旧设备的实测分开记录。


ImmortalWrt v25.12.2 的 IPQ40xx 设备模板声明兼容版本 `1.1`，原因是 swconfig 配置不能迁移到 DSA。该版本用 `new_supported_devices` 登记设备，旧 `supported_devices` 只含兼容性警告。候选校验读取实际生效的字段并要求精确匹配 `p2w,r619ac-128m`。旧设备使用的实际兼容值和元数据解析代码仍需比对。即使 NAND 写入路径相符，旧验证器若拒绝镜像也必须停止，不能将元数据警告作为强刷依据。[IPQ40xx 兼容声明](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/target/linux/ipq40xx/image/Makefile) · [升级元数据检查](https://github.com/immortalwrt/immortalwrt/blob/v25.12.2/package/base-files/files/lib/upgrade/fwtool.sh)


[第二阶段候选静态验证](https://github.com/coolgull/R619AC-Lite/actions/runs/46872710174) 确认了新版设备标识、FIT 配置、内嵌 DTB NAND 范围和 factory UBI 卷表。sysupgrade 中的内核为 3,706,240 B，根文件系统为 33,766,400 B。按用户报告的 1,000 个 LEB 估算剩余 704 个 LEB（85.25 MiB），未计入旧机 `rootfs_data_max`、设备实际保留量或坏块变化。静态检查未验证旧引导器是否能成功加载新版 FIT。实际刷机前仍需核对旧分区偏移、启动环境和 MIBIB、兼容版本校验，以及无需修改 NOR 的救援和回退路径。
