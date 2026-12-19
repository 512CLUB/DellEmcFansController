import Foundation

public struct CommandResult: Equatable, Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String

    public init(exitCode: Int32, stdout: String, stderr: String) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }

    public var isSuccess: Bool {
        exitCode == 0
    }

    public var combinedOutput: String {
        [stdout, stderr]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}

public protocol CommandExecutor: Sendable {
    func execute(executablePath: String, arguments: [String], timeoutSeconds: TimeInterval) async throws -> CommandResult
}

public enum IPMIServiceError: LocalizedError, Equatable, Sendable {
    case ipmitoolNotFound
    case invalidConfiguration(String)
    case processLaunchFailed(String)
    case timedOut(TimeInterval)
    case commandFailed(exitCode: Int32, message: String)

    public var errorDescription: String? {
        switch self {
        case .ipmitoolNotFound:
            return "未找到 ipmitool。请运行 `brew install ipmitool` 安装，或在设置中指定 ipmitool 路径。"
        case .invalidConfiguration(let reason):
            return "配置无效：\(reason)"
        case .processLaunchFailed(let reason):
            return "无法启动 ipmitool：\(reason)"
        case .timedOut(let seconds):
            return "连接超时（\(Int(seconds)) 秒），请检查 iDRAC IP、网络连通性及 IPMI over LAN 设置。"
        case .commandFailed(let exitCode, let message):
            let lower = message.lowercased()
            if lower.contains("insufficient resources for session") {
                return "iDRAC IPMI 会话数已满，请等待 1 分钟待旧会话释放或重置 iDRAC 后再试。"
            }
            if lower.contains("rakp 4") || lower.contains("rakp 3") {
                return "IPMI 认证握手失败（RAKP 3/4）：请检查 iDRAC 是否设置了 IPMI 加密密钥 (Encryption Key / Kg)，或尝试切换 Cipher Suite 为 3。"
            }
            let detail = message.isEmpty ? "退出码 \(exitCode)" : message
            return "IPMI 命令执行失败（退出码 \(exitCode)）：\(detail)"
        }
    }
}

public struct ProcessCommandExecutor: CommandExecutor {
    public init() {}

    public func execute(
        executablePath: String,
        arguments: [String],
        timeoutSeconds: TimeInterval = 15
    ) async throws -> CommandResult {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executablePath)
                process.arguments = arguments

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                let stdoutHandle = stdoutPipe.fileHandleForReading
                let stderrHandle = stderrPipe.fileHandleForReading

                let dataLock = NSLock()
                var stdoutData = Data()
                var stderrData = Data()

                let readGroup = DispatchGroup()
                readGroup.enter()
                DispatchQueue.global(qos: .utility).async {
                    let data = stdoutHandle.readDataToEndOfFile()
                    dataLock.lock()
                    stdoutData = data
                    dataLock.unlock()
                    readGroup.leave()
                }

                readGroup.enter()
                DispatchQueue.global(qos: .utility).async {
                    let data = stderrHandle.readDataToEndOfFile()
                    dataLock.lock()
                    stderrData = data
                    dataLock.unlock()
                    readGroup.leave()
                }

                do {
                    try process.run()
                } catch {
                    try? stdoutHandle.close()
                    try? stderrHandle.close()
                    continuation.resume(throwing: IPMIServiceError.processLaunchFailed(error.localizedDescription))
                    return
                }

                let timeoutFlagLock = NSLock()
                var didTimeout = false

                let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
                timer.schedule(deadline: .now() + timeoutSeconds)
                timer.setEventHandler {
                    if process.isRunning {
                        timeoutFlagLock.lock()
                        didTimeout = true
                        timeoutFlagLock.unlock()
                        process.terminate()
                    }
                }
                timer.resume()

                process.waitUntilExit()
                timer.cancel()
                readGroup.wait()

                timeoutFlagLock.lock()
                let timedOut = didTimeout
                timeoutFlagLock.unlock()

                if timedOut {
                    continuation.resume(throwing: IPMIServiceError.timedOut(timeoutSeconds))
                    return
                }

                dataLock.lock()
                let outStr = String(data: stdoutData, encoding: .utf8) ?? ""
                let errStr = String(data: stderrData, encoding: .utf8) ?? ""
                dataLock.unlock()

                continuation.resume(
                    returning: CommandResult(
                        exitCode: process.terminationStatus,
                        stdout: outStr,
                        stderr: errStr
                    )
                )
            }
        }
    }
}
