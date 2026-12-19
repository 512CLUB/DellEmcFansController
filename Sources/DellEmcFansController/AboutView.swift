import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor, Color.blue.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 68, height: 68)
                    .shadow(color: Color.accentColor.opacity(0.3), radius: 8, y: 4)

                Image(systemName: "fanblades.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 4) {
                Text("Dell EMC Fans Controller")
                    .font(.title2.bold())
                Text("macOS 原生版 • v\(AppViewModel.appVersion)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text("基于 Dell iDRAC IPMI over LAN 的服务器风扇转速控制与传感器监控工具。支持全局调速、6 路独立风扇调速、预设模式以及自动刷新传感器状态。")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("致谢与原项目")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Text("原 Windows 版本由 zzccchen 开发（fork 自 cw1997 和 jiafeng5513）。")
                    .font(.caption)
                Link(
                    "https://github.com/zzccchen/DellEmcFansController",
                    destination: URL(string: "https://github.com/zzccchen/DellEmcFansController")!
                )
                .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Spacer()
                Button("关闭") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 400)
    }
}
