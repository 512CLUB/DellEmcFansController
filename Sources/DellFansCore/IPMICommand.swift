import Foundation

public enum IPMICommand: Equatable, Sendable {
    case resetToAuto
    case disableAutoMode
    case setAllFansSpeed(percent: Int)
    case setFanSpeed(fanNumber: Int, percent: Int)
    case fetchSensors

    public var payloadArguments: [String] {
        switch self {
        case .resetToAuto:
            return ["raw", "0x30", "0x30", "0x01", "0x01"]
        case .disableAutoMode:
            return ["raw", "0x30", "0x30", "0x01", "0x00"]
        case .setAllFansSpeed(let percent):
            let clamped = IPMIConfig.clampSpeed(percent)
            return ["raw", "0x30", "0x30", "0x02", "0xff", Self.hexByte(clamped)]
        case .setFanSpeed(let fanNumber, let percent):
            let index = max(1, min(IPMIConfig.fanCount, fanNumber)) - 1
            let clamped = IPMIConfig.clampSpeed(percent)
            return ["raw", "0x30", "0x30", "0x02", Self.hexByte(index), Self.hexByte(clamped)]
        case .fetchSensors:
            return ["sensor"]
        }
    }

    public func fullArguments(config: IPMIConfig) -> [String] {
        var args = ["-I", "lanplus"]
        if !config.trimmedCipherSuite.isEmpty {
            args += ["-C", config.trimmedCipherSuite]
        }
        if !config.trimmedEncryptionKeyHex.isEmpty {
            args += ["-y", config.trimmedEncryptionKeyHex]
        }
        args += [
            "-H", config.trimmedIP,
            "-U", config.trimmedUser,
            "-P", config.password
        ]
        return args + payloadArguments
    }

    public func redactedCommandLine(executablePath: String, config: IPMIConfig) -> String {
        let executableName = URL(fileURLWithPath: executablePath).lastPathComponent
        var redactedArgs = ["-I", "lanplus"]
        if !config.trimmedCipherSuite.isEmpty {
            redactedArgs += ["-C", config.trimmedCipherSuite]
        }
        if !config.trimmedEncryptionKeyHex.isEmpty {
            redactedArgs += ["-y", "******"]
        }
        redactedArgs += [
            "-H", config.trimmedIP,
            "-U", config.trimmedUser,
            "-P", "******"
        ]
        return ([executableName] + redactedArgs + payloadArguments).joined(separator: " ")
    }

    public var summary: String {
        switch self {
        case .resetToAuto:
            return "Reset fans to automatic mode"
        case .disableAutoMode:
            return "Disable automatic fan control"
        case .setAllFansSpeed(let percent):
            return "Set all fans to \(IPMIConfig.clampSpeed(percent))%"
        case .setFanSpeed(let fanNumber, let percent):
            return "Set Fan_\(fanNumber) to \(IPMIConfig.clampSpeed(percent))%"
        case .fetchSensors:
            return "Fetch iDRAC sensor states"
        }
    }

    private static func hexByte(_ value: Int) -> String {
        String(format: "0x%02x", value & 0xff)
    }
}
