# Dell EMC Fans Controller for macOS

在 Mac 上调戴尔服务器的风扇转速。这个版本用 SwiftUI 移植了 Windows 上的 [DellEmcFansController](https://github.com/zzccchen/DellEmcFansController)，通过 iDRAC 连接服务器。

可以统一调速，也可以单独调 6 路风扇。原版的 5 组预设都在，想交回给服务器控制时，点「恢复自动模式」。传感器页可以看温度、转速、电压和电流，支持自动刷新和搜索。

## 下载和使用

1. 到 [Releases](https://github.com/512CLUB/DellEmcFansController/releases/latest) 下载 `.dmg`，双击打开，然后把应用图标拖到窗口里的「应用程序」。支持 macOS 13 及以上，Apple Silicon 和 Intel 都能用。发布包用了临时签名，尚未经过 Apple 公证。
2. 在 Mac 上运行 `brew install ipmitool`。如果已经装过，也可以在应用里手动指定路径。
3. 在服务器的 iDRAC 设置里开启 **IPMI over LAN**，然后在应用里填写 iDRAC 的 IP、用户名和密码。

## 从源码运行

装好 Xcode 后，在项目目录运行：

```bash
swift run
swift test
./scripts/build-app.sh
```

打包后会生成 `dist/DellEmcFansController.app`。给打包脚本加上 `--bundle-ipmitool`，可以把本机的 `ipmitool` 一起装进去。

连接和调速设置保存在 `~/Library/Application Support/DellEmcFansController/config.json`。

## 给 AI Agent 用的接口

从 v1.0.3 开始，可以直接调用应用包里的可执行文件。它复用当前 macOS 用户在界面里保存的 iDRAC 配置，无需打开应用窗口。

```bash
app="/Applications/DellEmcFansController.app/Contents/MacOS/DellEmcFansController"
"$app" --api info
"$app" --api sensors
"$app" --api presets
"$app" --api set-all --allow-write 35
"$app" --api set-fan --allow-write 2 40
"$app" --api apply-preset --allow-write one-node-left
"$app" --api auto --allow-write
```

每次调用会在 stdout 输出一行 JSON，包含 `apiVersion` 和 `ok`。失败时退出码为 1，JSON 里的 `error` 是机器可读的错误码。风扇编号为 1–6，转速为 10–100 的整数百分比，预设 ID 可通过 `presets` 查询。从源码调用时，可以用 `swift run DellEmcFansController --api info`。

调速命令会将服务器切到手动模式。请让 Agent 串行下发调速命令，并在任务结束时调用 `auto`。如果写入返回 `ipmi_request_failed`，服务器可能已经切到手动模式或应用了部分设置，应检查服务器状态并视需要恢复自动模式。

## 赞赏

如果这个小工具帮到了你，欢迎用微信扫码赞赏。谢谢！

<a href="docs/images/wechat-appreciation.jpg"><img src="docs/images/wechat-appreciation.jpg" alt="Super Gary 的微信赞赏码" width="360"></a>

## 许可证

沿用原项目的 [Apache-2.0](LICENSE) 许可证。感谢原版作者 zzccchen、cw1997 和 jiafeng5513。
