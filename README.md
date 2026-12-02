# R619AC-Lite

为竞斗云 2.0（P&W R619AC 128M NAND）设计的精简 ImmortalWrt 固件工程。用于便携无线接入、PassWall2 代理及授权后的 ZeroTier 远程维护。固件设计为通用空白配置，首次从有线 LAN 的 `192.168.1.1` 配置。

第二阶段以 **ImmortalWrt v25.12.2** 为目标。方案 B 使用同版本 SDK 构建 PassWall2 和简体中文 APK，再用 ImageBuilder 组装 `p2w_r619ac-128m`。候选状态以构建日志和静态验证报告为准；旧系统升级路径仍待引导与恢复证据。

在 Linux x86_64 上，按 [构建指南](docs/BUILD-STRATEGY.md#构建和维护入口) 安装宿主依赖后运行：

```sh
scripts/build.sh --preflight
scripts/build.sh
scripts/check-updates.sh
```

第二阶段测试候选已通过 [GitHub Actions 静态验证](https://github.com/coolgull/R619AC-Lite/actions/runs/46872710174)。[下载测试归档](https://github.com/coolgull/R619AC-Lite/actions/runs/46872710174/artifacts/15599378635) 包含 sysupgrade（35.74 MiB）、factory.ubi（37.25 MiB）、同版官方 initramfs 救援镜像、两个 SDK APK、235 包清单和 SHA256。候选固件未经实机验收，不可据此刷机。

| 文档 | 用途 |
| --- | --- |
| [工程规范](AGENTS.md) | 范围、依赖和设备操作约束 |
| [需求清单](docs/REQUIREMENTS.md) | 硬件清单、功能及交付目标 |
| [系统设计](docs/DESIGN.md) | 网络、代理、远程管理、USB 和恢复 |
| [上游调查](docs/RESEARCH.md) | 版本、设备、产物和协议证据 |
| [构建策略](docs/BUILD-STRATEGY.md) | 构建路线、软件包清单和第二阶段入口 |
| [刷机安全](docs/FLASH-SAFETY.md) | 新旧布局差异、取证和升级门槛 |
| [测试计划](docs/TEST-PLAN.md) | 构建、功能、资源及 72 小时验收 |
