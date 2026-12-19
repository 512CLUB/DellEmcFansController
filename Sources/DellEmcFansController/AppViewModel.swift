import AppKit
import DellFansCore
import Foundation
import SwiftUI

public enum StatusBannerLevel: Equatable {
    case idle
    case working
    case success
    case error
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published var ip: String {
        didSet { scheduleSaveConfig() }
    }
    @Published var user: String {
        didSet { scheduleSaveConfig() }
    }
    @Published var password: String {
        didSet { scheduleSaveConfig() }
    }
    @Published var encryptionKeyHex: String {
        didSet { scheduleSaveConfig() }
    }
    @Published var cipherSuite: String {
        didSet { scheduleSaveConfig() }
    }
    @Published var customIpmitoolPath: String {
        didSet {
            scheduleSaveConfig()
            refreshIpmitoolStatus()
        }
    }

    @Published var allFansSpeed: Int {
        didSet { scheduleSaveConfig() }
    }
    @Published var fanSpeeds: [Int] {
        didSet { scheduleSaveConfig() }
    }

    @Published var autoRefreshEnabled: Bool {
        didSet {
            scheduleSaveConfig()
            restartAutoRefreshTask()
        }
    }
    @Published var autoRefreshIntervalSeconds: Int {
        didSet {
            scheduleSaveConfig()
            restartAutoRefreshTask()
        }
    }

    @Published var sensors: [SensorReading] = []
    @Published var selectedCategory: SensorCategory = .all
    @Published var sensorSearchText: String = ""
    @Published var lastSensorRefresh: Date?

    @Published var detectedIpmitoolPath: String?
    @Published var isBusy: Bool = false
    @Published var isRefreshingSensors: Bool = false
    @Published var statusLevel: StatusBannerLevel = .idle
    @Published var statusMessage: String = "就绪"
    @Published var commandLogs: [CommandLogEntry] = []
    @Published var activePresetID: String?

    private let store: IPMIConfigStore
    private let service: DellFanService
    private var saveWorkItem: DispatchWorkItem?
    private var autoRefreshTask: Task<Void, Never>?
    private var consecutiveAutoRefreshFailures = 0
    private var isInitializing = true

    static let appVersion = "1.0.2-macOS"
    static let refreshIntervalOptions = [5, 10, 20, 30, 60]

    init(
        store: IPMIConfigStore = IPMIConfigStore(),
        service: DellFanService = DellFanService()
    ) {
        self.store = store
        self.service = service

        let loaded = store.load()
        self.ip = loaded.ip
        self.user = loaded.user
        self.password = loaded.password
        self.encryptionKeyHex = loaded.encryptionKeyHex
        self.cipherSuite = loaded.cipherSuite
        self.customIpmitoolPath = loaded.customIpmitoolPath
        self.allFansSpeed = loaded.allFansSpeed
        self.fanSpeeds = loaded.fanSpeeds
        self.autoRefreshEnabled = loaded.autoRefreshEnabled
        self.autoRefreshIntervalSeconds = loaded.autoRefreshIntervalSeconds

        self.isInitializing = false
        self.refreshIpmitoolStatus()
        self.restartAutoRefreshTask()
    }

    deinit {
        autoRefreshTask?.cancel()
    }

    var currentConfig: IPMIConfig {
        IPMIConfig(
            ip: ip,
            user: user,
            password: password,
            encryptionKeyHex: encryptionKeyHex,
            cipherSuite: cipherSuite,
            customIpmitoolPath: customIpmitoolPath,
            autoRefreshEnabled: autoRefreshEnabled,
            autoRefreshIntervalSeconds: autoRefreshIntervalSeconds,
            allFansSpeed: allFansSpeed,
            fanSpeeds: fanSpeeds
        )
    }

    var filteredSensors: [SensorReading] {
        sensors.filter { sensor in
            let matchesCategory = selectedCategory == .all || sensor.category == selectedCategory
            guard matchesCategory else { return false }
            let query = sensorSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return true }
            return sensor.name.localizedCaseInsensitiveContains(query)
                || sensor.unit.localizedCaseInsensitiveContains(query)
                || sensor.status.localizedCaseInsensitiveContains(query)
                || sensor.value.localizedCaseInsensitiveContains(query)
        }
    }

    func updateAllFansSpeed(_ newSpeed: Int) {
        let clamped = IPMIConfig.clampSpeed(newSpeed)
        allFansSpeed = clamped
        fanSpeeds = Array(repeating: clamped, count: IPMIConfig.fanCount)
        activePresetID = nil
    }

    func updateFanSpeed(index: Int, speed: Int) {
        guard index >= 0 && index < fanSpeeds.count else { return }
        fanSpeeds[index] = IPMIConfig.clampSpeed(speed)
        activePresetID = nil
    }

    func refreshIpmitoolStatus() {
        detectedIpmitoolPath = service.resolveExecutablePath(customPath: customIpmitoolPath)
    }

    func chooseCustomIpmitoolPath() {
        let panel = NSOpenPanel()
        panel.title = "选择 ipmitool 可执行文件"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.directoryURL = URL(fileURLWithPath: "/opt/homebrew/bin")

        if panel.runModal() == .OK, let url = panel.url {
            customIpmitoolPath = url.path
            if detectedIpmitoolPath != nil {
                setStatus(.success, "已选择 ipmitool：\(url.path)")
            } else {
                setStatus(.error, "所选文件不可执行：\(url.path)")
            }
        }
    }

    func copyBrewInstallCommand() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString("brew install ipmitool", forType: .string)
        setStatus(.success, "已复制安装命令：brew install ipmitool")
    }

    func openWebConsole() {
        guard let url = currentConfig.webConsoleURL else {
            setStatus(.error, "请先填写有效的 iDRAC IP 地址")
            return
        }
        NSWorkspace.shared.open(url)
    }

    func setAllFans() {
        let target = IPMIConfig.clampSpeed(allFansSpeed)
        fanSpeeds = Array(repeating: target, count: IPMIConfig.fanCount)
        activePresetID = nil

        runFanAction(workingMessage: "正在设置全部风扇转速为 \(target)%…") { [service, config = currentConfig] logHandler in
            try await service.setAllFansSpeed(percent: target, config: config, onLog: logHandler)
            return "已将全部风扇转速设置为 \(target)%"
        }
    }

    func setSingleFan(fanNumber: Int) {
        let index = fanNumber - 1
        guard index >= 0 && index < fanSpeeds.count else { return }
        let target = IPMIConfig.clampSpeed(fanSpeeds[index])
        activePresetID = nil

        runFanAction(workingMessage: "正在设置 Fan_\(fanNumber) 转速为 \(target)%…") { [service, config = currentConfig] logHandler in
            try await service.setFanSpeed(fanNumber: fanNumber, percent: target, config: config, onLog: logHandler)
            return "已将 Fan_\(fanNumber) 转速设置为 \(target)%"
        }
    }

    func resetToAutoMode() {
        activePresetID = nil
        runFanAction(workingMessage: "正在恢复 Dell iDRAC 自动温控模式…") { [service, config = currentConfig] logHandler in
            try await service.resetToAuto(config: config, onLog: logHandler)
            return "已恢复自动温控模式 (Auto Mode)"
        }
    }

    func applyPreset(_ preset: FanPreset) {
        fanSpeeds = preset.speeds
        activePresetID = preset.id

        runFanAction(workingMessage: "正在应用「\(preset.name)」(\(preset.speedSummary))…") { [service, config = currentConfig] logHandler in
            try await service.applyPreset(preset, config: config, onLog: logHandler)
            return "已应用「\(preset.name)」"
        }
    }

    func refreshSensorsNow(silentIfBusy: Bool = false) {
        if isRefreshingSensors {
            if !silentIfBusy {
                setStatus(.working, "传感器正在刷新中…")
            }
            return
        }

        let config = currentConfig
        isRefreshingSensors = true
        if !silentIfBusy {
            setStatus(.working, "正在获取 iDRAC 传感器数据…")
        }

        Task { [weak self] in
            guard let self else { return }
            do {
                let readings = try await service.fetchSensors(config: config) { [weak self] entry in
                    Task { @MainActor in
                        self?.appendLog(entry)
                    }
                }
                self.sensors = readings
                self.lastSensorRefresh = Date()
                self.isRefreshingSensors = false
                self.consecutiveAutoRefreshFailures = 0
                if readings.isEmpty {
                    self.setStatus(.success, "刷新完成，但未解析到温度/风扇/电源传感器数据")
                } else {
                    self.setStatus(.success, "传感器刷新完成（共 \(readings.count) 项）")
                }
            } catch {
                self.isRefreshingSensors = false
                if silentIfBusy {
                    self.consecutiveAutoRefreshFailures += 1
                    if self.consecutiveAutoRefreshFailures >= 3 {
                        self.autoRefreshEnabled = false
                        self.setStatus(.error, "连续 3 次自动刷新失败，已自动暂停以防占满 iDRAC 会话：\(error.localizedDescription)")
                        return
                    }
                }
                self.setStatus(.error, error.localizedDescription)
            }
        }
    }

    func clearLogs() {
        commandLogs.removeAll()
    }

    private func runFanAction(
        workingMessage: String,
        operation: @escaping @Sendable (@escaping @Sendable (CommandLogEntry) -> Void) async throws -> String
    ) {
        guard !isBusy else { return }
        isBusy = true
        setStatus(.working, workingMessage)

        Task { [weak self] in
            guard let self else { return }
            do {
                let successMessage = try await operation { [weak self] entry in
                    Task { @MainActor in
                        self?.appendLog(entry)
                    }
                }
                self.isBusy = false
                self.setStatus(.success, successMessage)
            } catch {
                self.isBusy = false
                self.setStatus(.error, error.localizedDescription)
            }
        }
    }

    private func appendLog(_ entry: CommandLogEntry) {
        commandLogs.insert(entry, at: 0)
        if commandLogs.count > 100 {
            commandLogs.removeLast(commandLogs.count - 100)
        }
    }

    private func setStatus(_ level: StatusBannerLevel, _ message: String) {
        statusLevel = level
        statusMessage = message
    }

    private func scheduleSaveConfig() {
        guard !isInitializing else { return }
        saveWorkItem?.cancel()
        let snapshot = currentConfig
        let store = self.store
        let work = DispatchWorkItem {
            try? store.save(snapshot)
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    private func restartAutoRefreshTask() {
        autoRefreshTask?.cancel()
        autoRefreshTask = nil

        guard autoRefreshEnabled else {
            consecutiveAutoRefreshFailures = 0
            return
        }
        consecutiveAutoRefreshFailures = 0
        let interval = max(3, autoRefreshIntervalSeconds)

        autoRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(interval) * 1_000_000_000)
                guard !Task.isCancelled else { break }
                await MainActor.run {
                    self?.refreshSensorsNow(silentIfBusy: true)
                }
            }
        }
    }
}
