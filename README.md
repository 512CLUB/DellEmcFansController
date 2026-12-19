# Dell EMC Fans Controller for macOS | 戴尔服务器风扇转速控制工具（macOS 原生版）

本项目是 [zzccchen/DellEmcFansController](https://github.com/zzccchen/DellEmcFansController)（v1.0.2）的 **macOS 原生 SwiftUI 移植与增强版本**，用于通过 Dell iDRAC 的 IPMI over LAN 功能远程调节戴尔服务器风扇转速并实时监控温度、风扇转速及电源传感器状态。

## 功能特性

- **原生 macOS 体验**：基于 SwiftUI + AppKit 开发，支持 Apple Silicon (M 系列) 与 Intel Mac，自动适配深色/浅色模式，无需 Electron 或 .NET 运行时。
- **完整保留原版全部控制功能**：
  - **iDRAC 连接配置**：支持保存 IP、用户名、密码（带密码明文切换）以及一键打开 iDRAC Web 控制台。
  - **全局风扇调速**：滑动条与步进器调节 10% – 100% 转速，支持一键「应用全部风扇」及「恢复自动模式」（`raw 0x30 0x30 0x01 0x01`）。
  - **6 路独立风扇控制（Fan_1 – Fan_6）**：分别对应 `0x00` – `0x05`，独立调节并下发转速。
  - **5 组内置预设模式**（与原版 v1.0.2 完全一致）：
    - `Silent Mode`：`[15, 15, 15, 15, 15, 15]`
    - `One Node Mode (L)`：`[25, 40, 30, 25, 20, 20]`
    - `One Node Mode (R)`：`[20, 20, 25, 30, 40, 25]`
    - `Two Node Mode (ECO)`：`[15, 23, 20, 20, 23, 15]`
    - `Two Node Mode (125W)`：`[25, 40, 30, 30, 40, 25]`
  - **传感器监控（States）**：实时解析温度（Temp）、风扇（RPM）、电压（Voltage）、电流（Current）及完整告警/故障上下限阈值。
- **macOS 版新增增强**：
  - **自动刷新传感器**：补齐原版未实现的自动刷新功能（支持 5s / 10s / 20s / 30s / 60s 间隔），并支持按分类筛选与关键字搜索。
  - **全异步非阻塞执行**：所有 `ipmitool` 操作在后台执行并带有 15 秒超时保护，避免界面卡死。
  - **参数安全调用**：直接通过 `Process` 参数数组调用 `ipmitool`，避免 Shell 注入及特殊字符密码解析错误。
  - **可视化状态栏与脱敏执行日志**：实时显示操作成功/失败反馈，并可展开查看密码已脱敏的 `ipmitool` 执行记录。
  - **自动探测 `ipmitool`**：自动检测 App 内置路径、Homebrew（`/opt/homebrew/bin/ipmitool`、`/usr/local/bin/ipmitool`）、MacPorts 与 `PATH`，也支持手动指定路径。

## 前置条件

1. 在戴尔服务器 iDRAC 设置中开启 **IPMI over LAN**。
2. 在 macOS 上安装 `ipmitool`（推荐使用 Homebrew）：

```bash
brew install ipmitool
```

## 构建与运行

需要 macOS 13.0+ 及 Xcode（SwiftUI 宏与 XCTest 依赖 Xcode 工具链）。若本机默认 `xcode-select` 指向 Command Line Tools，可在命令前加上 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`，打包脚本会自动检测并切换。

### 1. 直接运行（开发模式）

```bash
swift run
```

### 2. 运行单元测试

```bash
swift test
```

### 3. 打包独立 `.app` 应用

```bash
./scripts/build-app.sh
```

打包完成后会生成 `dist/DellEmcFansController.app`，可直接双击运行或拖入 `/Applications`（应用程序）文件夹。

如果希望将本机已安装的 `ipmitool` 一并打包进 `.app` 中，可运行：

```bash
./scripts/build-app.sh --bundle-ipmitool
```

## 配置文件位置

连接配置与调速偏好会自动保存在：

```
~/Library/Application Support/DellEmcFansController/config.json
```

## 致谢

- 原 Windows 项目：[zzccchen/DellEmcFansController](https://github.com/zzccchen/DellEmcFansController)（fork 自 `cw1997` 和 `jiafeng5513`）
- 本项目沿用 Apache-2.0 许可证。
