import Foundation

public struct CommandLogEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let summary: String
    public let redactedCommand: String
    public let output: String
    public let isSuccess: Bool

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        summary: String,
        redactedCommand: String,
        output: String,
        isSuccess: Bool
    ) {
        self.id = id
        self.timestamp = timestamp
        self.summary = summary
        self.redactedCommand = redactedCommand
        self.output = output
        self.isSuccess = isSuccess
    }
}

public struct DellFanService: Sendable {
    private let executor: any CommandExecutor
    private let timeoutSeconds: TimeInterval
    private let locator: @Sendable (String) -> String?

    public init(
        executor: any CommandExecutor = ProcessCommandExecutor(),
        timeoutSeconds: TimeInterval = 15,
        locator: @escaping @Sendable (String) -> String? = { customPath in
            IPMIToolLocator.locate(customPath: customPath)
        }
    ) {
        self.executor = executor
        self.timeoutSeconds = timeoutSeconds
        self.locator = locator
    }

    public func resolveExecutablePath(customPath: String) -> String? {
        locator(customPath)
    }

    public func resetToAuto(
        config: IPMIConfig,
        onLog: (@Sendable (CommandLogEntry) -> Void)? = nil
    ) async throws {
        _ = try await run(command: .resetToAuto, config: config, onLog: onLog)
    }

    public func setAllFansSpeed(
        percent: Int,
        config: IPMIConfig,
        onLog: (@Sendable (CommandLogEntry) -> Void)? = nil
    ) async throws {
        _ = try await run(command: .disableAutoMode, config: config, onLog: onLog)
        _ = try await run(command: .setAllFansSpeed(percent: percent), config: config, onLog: onLog)
    }

    public func setFanSpeed(
        fanNumber: Int,
        percent: Int,
        config: IPMIConfig,
        onLog: (@Sendable (CommandLogEntry) -> Void)? = nil
    ) async throws {
        _ = try await run(command: .disableAutoMode, config: config, onLog: onLog)
        _ = try await run(command: .setFanSpeed(fanNumber: fanNumber, percent: percent), config: config, onLog: onLog)
    }

    public func applyPreset(
        _ preset: FanPreset,
        config: IPMIConfig,
        onLog: (@Sendable (CommandLogEntry) -> Void)? = nil
    ) async throws {
        _ = try await run(command: .disableAutoMode, config: config, onLog: onLog)
        for (index, speed) in preset.speeds.prefix(IPMIConfig.fanCount).enumerated() {
            _ = try await run(
                command: .setFanSpeed(fanNumber: index + 1, percent: speed),
                config: config,
                onLog: onLog
            )
        }
    }

    public func fetchSensors(
        config: IPMIConfig,
        onLog: (@Sendable (CommandLogEntry) -> Void)? = nil
    ) async throws -> [SensorReading] {
        let result = try await run(command: .fetchSensors, config: config, onLog: onLog)
        return SensorParser.parse(result.stdout)
    }

    private func validate(_ config: IPMIConfig) throws {
        if config.trimmedIP.isEmpty {
            throw IPMIServiceError.invalidConfiguration("请填写 iDRAC IP 地址")
        }
        if config.trimmedUser.isEmpty {
            throw IPMIServiceError.invalidConfiguration("请填写 iDRAC 用户名")
        }
    }

    private func run(
        command: IPMICommand,
        config: IPMIConfig,
        onLog: (@Sendable (CommandLogEntry) -> Void)?
    ) async throws -> CommandResult {
        try validate(config)

        guard let executablePath = locator(config.customIpmitoolPath) else {
            throw IPMIServiceError.ipmitoolNotFound
        }

        let args = command.fullArguments(config: config)
        let redacted = command.redactedCommandLine(executablePath: executablePath, config: config)

        do {
            let result = try await executor.execute(
                executablePath: executablePath,
                arguments: args,
                timeoutSeconds: timeoutSeconds
            )
            let entry = CommandLogEntry(
                summary: command.summary,
                redactedCommand: redacted,
                output: result.combinedOutput,
                isSuccess: result.isSuccess
            )
            onLog?(entry)

            if !result.isSuccess {
                throw IPMIServiceError.commandFailed(
                    exitCode: result.exitCode,
                    message: result.combinedOutput
                )
            }
            return result
        } catch let error as IPMIServiceError {
            if case .commandFailed = error {
                throw error
            }
            let entry = CommandLogEntry(
                summary: command.summary,
                redactedCommand: redacted,
                output: error.localizedDescription,
                isSuccess: false
            )
            onLog?(entry)
            throw error
        }
    }
}
