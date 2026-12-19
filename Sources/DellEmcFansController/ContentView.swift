import DellFansCore
import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: AppViewModel

    @State private var showPassword = false
    @State private var showAboutSheet = false
    @State private var showIpmitoolPopover = false
    @State private var showLogDrawer = false

    private let fanColumns = [
        GridItem(.flexible(minimum: 340), spacing: 12),
        GridItem(.flexible(minimum: 340), spacing: 12)
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                if viewModel.detectedIpmitoolPath == nil {
                    missingIpmitoolBanner
                }

                connectionCard
                allFansAndPresetsCard
                individualFansCard
                sensorMonitorCard
            }
            .padding(14)

            if showLogDrawer {
                Divider()
                commandLogDrawer
            }

            Divider()
            statusFooterBar
        }
        .frame(minWidth: 920, minHeight: 700)
        .sheet(isPresented: $showAboutSheet) {
            AboutView()
        }
    }

    // MARK: - Missing ipmitool Banner

    private var missingIpmitoolBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 2) {
                Text("未检测到 ipmitool")
                    .font(.headline)
                Text("请通过 Homebrew 安装（brew install ipmitool），或手动选择本机 ipmitool 可执行文件路径。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("复制 brew 安装命令") {
                viewModel.copyBrewInstallCommand()
            }

            Button("选择路径…") {
                viewModel.chooseCustomIpmitoolPath()
            }

            Button("重新检测") {
                viewModel.refreshIpmitoolStatus()
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - iDRAC Connection Card

    private var connectionCard: some View {
        GroupBox {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Text("IP")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("192.168.1.100", text: $viewModel.ip)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 130, maxWidth: 165)
                }

                HStack(spacing: 6) {
                    Text("用户")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("root", text: $viewModel.user)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 90, maxWidth: 120)
                }

                HStack(spacing: 6) {
                    Text("密码")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                    Group {
                        if showPassword {
                            TextField("calvin", text: $viewModel.password)
                        } else {
                            SecureField("calvin", text: $viewModel.password)
                        }
                    }
                    .textFieldStyle(.roundedBorder)
                    .frame(minWidth: 100, maxWidth: 135)

                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help(showPassword ? "隐藏密码" : "显示密码")
                }

                Spacer(minLength: 4)

                Button {
                    viewModel.openWebConsole()
                } label: {
                    Label("iDRAC Web", systemImage: "globe")
                }
                .help("在浏览器中打开 Dell iDRAC Web 控制台")

                Button {
                    showIpmitoolPopover.toggle()
                } label: {
                    Label(
                        viewModel.detectedIpmitoolPath == nil ? "IPMI 设置" : "IPMI 设置",
                        systemImage: viewModel.detectedIpmitoolPath == nil ? "exclamationmark.triangle.fill" : "gearshape"
                    )
                    .foregroundStyle(viewModel.detectedIpmitoolPath == nil ? .orange : .primary)
                }
                .popover(isPresented: $showIpmitoolPopover, arrowEdge: .bottom) {
                    ipmitoolSettingsPopover
                }

                Button {
                    showAboutSheet = true
                } label: {
                    Label("关于", systemImage: "info.circle")
                }
            }
            .padding(.vertical, 2)
        } label: {
            Label("iDRAC 连接配置", systemImage: "server.rack")
                .font(.headline)
        }
    }

    private var ipmitoolSettingsPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("IPMI 高级连接与工具设置")
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("IPMI 加密密钥 / Encryption Key (Hex, 对应 -y)")
                    .font(.caption.weight(.medium))
                TextField("留空表示默认无密钥（全 0）；如 iDRAC 已配置则填入 40 位十六进制密钥", text: $viewModel.encryptionKeyHex)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.caption, design: .monospaced))
                Text("若出现 RAKP 3/4 握手失败，请在 iDRAC「网络 → IPMI 设置 → 加密密钥」中查看或重置为 0000000000000000000000000000000000000000。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Text("Cipher Suite (-C)")
                    .font(.caption.weight(.medium))
                Spacer()
                Picker("", selection: $viewModel.cipherSuite) {
                    Text("自动协商").tag("")
                    Text("Cipher 3 (SHA1, 推荐兼容老 iDRAC)").tag("3")
                    Text("Cipher 17 (SHA256)").tag("17")
                }
                .labelsHidden()
                .frame(width: 220)
            }

            Divider()

            if let path = viewModel.detectedIpmitoolPath {
                Label("ipmitool：\(path)", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
                    .textSelection(.enabled)
            } else {
                Label("未找到 ipmitool 可执行文件", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("自定义 ipmitool 路径（留空自动查找）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    TextField("/opt/homebrew/bin/ipmitool", text: $viewModel.customIpmitoolPath)
                        .textFieldStyle(.roundedBorder)
                    Button("浏览…") {
                        viewModel.chooseCustomIpmitoolPath()
                    }
                }
            }

            HStack {
                Button("复制 brew 安装命令") {
                    viewModel.copyBrewInstallCommand()
                }
                Spacer()
                Button("重新检测") {
                    viewModel.refreshIpmitoolStatus()
                }
            }
        }
        .padding(14)
        .frame(width: 420)
    }

    // MARK: - All Fans & Presets Card

    private var allFansAndPresetsCard: some View {
        GroupBox {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("全局转速")
                        .font(.callout.weight(.medium))
                        .frame(width: 60, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { Double(viewModel.allFansSpeed) },
                            set: { viewModel.updateAllFansSpeed(Int($0.rounded())) }
                        ),
                        in: Double(IPMIConfig.minSpeed)...Double(IPMIConfig.maxSpeed),
                        step: 1
                    )

                    HStack(spacing: 4) {
                        Text("\(viewModel.allFansSpeed)%")
                            .font(.system(.body, design: .monospaced).weight(.semibold))
                            .frame(width: 44, alignment: .trailing)

                        Stepper(
                            "",
                            value: Binding(
                                get: { viewModel.allFansSpeed },
                                set: { viewModel.updateAllFansSpeed($0) }
                            ),
                            in: IPMIConfig.minSpeed...IPMIConfig.maxSpeed,
                            step: 5
                        )
                        .labelsHidden()
                    }

                    Button {
                        viewModel.setAllFans()
                    } label: {
                        Label("应用全部风扇", systemImage: "fanblades")
                            .frame(minWidth: 112)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isBusy)

                    Button(role: .destructive) {
                        viewModel.resetToAutoMode()
                    } label: {
                        Label("恢复自动模式", systemImage: "arrow.counterclockwise")
                            .frame(minWidth: 112)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    .disabled(viewModel.isBusy)
                }

                Divider()

                HStack(spacing: 8) {
                    Text("预设模式")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)

                    ForEach(FanPreset.builtInPresets) { preset in
                        let isActive = viewModel.activePresetID == preset.id
                        Button {
                            viewModel.applyPreset(preset)
                        } label: {
                            VStack(spacing: 2) {
                                Text(preset.name)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Text(preset.localizedSubtitle)
                                    .font(.caption2)
                                    .foregroundStyle(isActive ? .white.opacity(0.9) : .secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.bordered)
                        .tint(isActive ? .accentColor : nil)
                        .help("\(preset.name) — \(preset.speedSummary)")
                        .disabled(viewModel.isBusy)
                    }
                }
            }
            .padding(.vertical, 2)
        } label: {
            Label("全部风扇转速控制 (%) 与快捷模式", systemImage: "dial.medium")
                .font(.headline)
        }
    }

    // MARK: - Individual Fans Card

    private var individualFansCard: some View {
        GroupBox {
            LazyVGrid(columns: fanColumns, spacing: 8) {
                ForEach(0..<IPMIConfig.fanCount, id: \.self) { index in
                    let fanNumber = index + 1
                    let currentSpeed = index < viewModel.fanSpeeds.count ? viewModel.fanSpeeds[index] : 20

                    HStack(spacing: 8) {
                        Text("Fan_\(fanNumber)")
                            .font(.system(.callout, design: .monospaced).weight(.semibold))
                            .frame(width: 48, alignment: .leading)

                        Slider(
                            value: Binding(
                                get: { Double(currentSpeed) },
                                set: { viewModel.updateFanSpeed(index: index, speed: Int($0.rounded())) }
                            ),
                            in: Double(IPMIConfig.minSpeed)...Double(IPMIConfig.maxSpeed),
                            step: 1
                        )

                        Text("\(currentSpeed)%")
                            .font(.system(.callout, design: .monospaced))
                            .frame(width: 38, alignment: .trailing)

                        Stepper(
                            "",
                            value: Binding(
                                get: { currentSpeed },
                                set: { viewModel.updateFanSpeed(index: index, speed: $0) }
                            ),
                            in: IPMIConfig.minSpeed...IPMIConfig.maxSpeed,
                            step: 5
                        )
                        .labelsHidden()

                        Button("设置") {
                            viewModel.setSingleFan(fanNumber: fanNumber)
                        }
                        .controlSize(.small)
                        .disabled(viewModel.isBusy)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                    )
                }
            }
            .padding(.vertical, 2)
        } label: {
            Label("独立风扇控制 (Fan_1 – Fan_6)", systemImage: "slider.horizontal.3")
                .font(.headline)
        }
    }

    // MARK: - Sensor Monitor Card

    private var sensorMonitorCard: some View {
        GroupBox {
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Button {
                        viewModel.refreshSensorsNow()
                    } label: {
                        Label("立即刷新", systemImage: "arrow.clockwise")
                    }
                    .disabled(viewModel.isRefreshingSensors)

                    if viewModel.isRefreshingSensors {
                        ProgressView()
                            .controlSize(.small)
                    }

                    Toggle("自动刷新", isOn: $viewModel.autoRefreshEnabled)
                        .toggleStyle(.checkbox)

                    Picker("", selection: $viewModel.autoRefreshIntervalSeconds) {
                        ForEach(AppViewModel.refreshIntervalOptions, id: \.self) { sec in
                            Text("\(sec) 秒").tag(sec)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 72)
                    .disabled(!viewModel.autoRefreshEnabled)

                    Spacer()

                    Picker("分类", selection: $viewModel.selectedCategory) {
                        ForEach(SensorCategory.allCases) { category in
                            Text(category.displayTitle).tag(category)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 240)

                    TextField("搜索传感器…", text: $viewModel.sensorSearchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)
                }

                if viewModel.filteredSensors.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: viewModel.sensors.isEmpty ? "thermometer.medium" : "magnifyingglass")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text(viewModel.sensors.isEmpty ? "点击「立即刷新」从 iDRAC 读取温度、风扇 RPM 与电源传感器状态" : "没有匹配的传感器项")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 150, maxHeight: .infinity)
                    .background(Color(nsColor: .textBackgroundColor).opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else {
                    Table(viewModel.filteredSensors) {
                        TableColumn("传感器") { item in
                            Text(item.name)
                                .font(.system(.callout, design: .monospaced))
                        }
                        .width(min: 110, ideal: 145)

                        TableColumn("读数") { item in
                            Text(item.value)
                                .font(.system(.callout, design: .monospaced).weight(.semibold))
                        }
                        .width(min: 70, ideal: 90)

                        TableColumn("单位") { item in
                            Text(item.unit)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        .width(min: 70, ideal: 95)

                        TableColumn("状态") { item in
                            statusPill(for: item)
                        }
                        .width(min: 55, ideal: 68)

                        TableColumn("Fault下限") { item in
                            Text(item.faultThresholdMin)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .width(min: 70, ideal: 88)

                        TableColumn("警告下限") { item in
                            Text(item.warningThresholdMin)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .width(min: 70, ideal: 88)

                        TableColumn("警告上限") { item in
                            Text(item.warningThresholdMax)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .width(min: 70, ideal: 88)

                        TableColumn("Fault上限") { item in
                            Text(item.faultThresholdMax)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .width(min: 70, ideal: 88)
                    }
                    .frame(minHeight: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
            .padding(.vertical, 2)
        } label: {
            HStack {
                Label("传感器状态 (States)", systemImage: "waveform.path.ecg")
                    .font(.headline)
                if let last = viewModel.lastSensorRefresh {
                    Text("更新于 \(last.formatted(date: .omitted, time: .standard))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func statusPill(for reading: SensorReading) -> some View {
        let color: Color = {
            switch reading.health {
            case .ok: return .green
            case .warning: return .orange
            case .critical: return .red
            case .unknown: return .secondary
            }
        }()

        Text(reading.status)
            .font(.system(.caption, design: .monospaced).weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(color)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }

    // MARK: - Command Log Drawer

    private var commandLogDrawer: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("IPMI 执行日志（密码已脱敏）", systemImage: "terminal")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                Button("清空日志") {
                    viewModel.clearLogs()
                }
                .controlSize(.small)
                .disabled(viewModel.commandLogs.isEmpty)
            }

            if viewModel.commandLogs.isEmpty {
                Text("暂无执行记录")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 16)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(viewModel.commandLogs) { log in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Image(systemName: log.isSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundStyle(log.isSuccess ? .green : .red)
                                    Text(log.timestamp.formatted(date: .omitted, time: .standard))
                                        .foregroundStyle(.secondary)
                                    Text(log.summary)
                                        .fontWeight(.medium)
                                }
                                .font(.caption)

                                Text("$ \(log.redactedCommand)")
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)

                                if !log.output.isEmpty {
                                    Text(log.output)
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(log.isSuccess ? Color.primary.opacity(0.8) : Color.red)
                                        .lineLimit(4)
                                        .textSelection(.enabled)
                                }
                            }
                            .padding(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(nsColor: .textBackgroundColor))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                    }
                }
                .frame(height: 130)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Footer Status Bar

    private var statusFooterBar: some View {
        HStack(spacing: 10) {
            Group {
                switch viewModel.statusLevel {
                case .idle:
                    Circle().fill(Color.secondary.opacity(0.5)).frame(width: 8, height: 8)
                case .working:
                    ProgressView().controlSize(.mini)
                case .success:
                    Circle().fill(Color.green).frame(width: 8, height: 8)
                case .error:
                    Circle().fill(Color.red).frame(width: 8, height: 8)
                }
            }

            Text(viewModel.statusMessage)
                .font(.caption)
                .foregroundStyle(viewModel.statusLevel == .error ? .red : .secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(viewModel.statusMessage)

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    showLogDrawer.toggle()
                }
            } label: {
                Label(
                    "执行日志 (\(viewModel.commandLogs.count))",
                    systemImage: showLogDrawer ? "chevron.down" : "chevron.up"
                )
                .font(.caption)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(nsColor: .underPageBackgroundColor))
    }
}
