import Foundation

public enum SensorCategory: String, CaseIterable, Identifiable, Encodable, Sendable {
    case all = "All"
    case temperature = "Temp"
    case fan = "RPM"
    case power = "Power"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .all: return "全部"
        case .temperature: return "温度"
        case .fan: return "风扇"
        case .power: return "电压/电流"
        }
    }
}

public enum SensorHealth: Equatable, Sendable {
    case ok
    case warning
    case critical
    case unknown
}

public struct SensorReading: Identifiable, Equatable, Encodable, Sendable {
    public let id: String
    public let name: String
    public let value: String
    public let unit: String
    public let status: String
    public let faultThresholdMin: String
    public let warningThresholdMin: String
    public let warningThresholdMax: String
    public let faultThresholdMax: String
    public let category: SensorCategory

    public init(
        id: String,
        name: String,
        value: String,
        unit: String,
        status: String,
        faultThresholdMin: String,
        warningThresholdMin: String,
        warningThresholdMax: String,
        faultThresholdMax: String,
        category: SensorCategory
    ) {
        self.id = id
        self.name = name
        self.value = value
        self.unit = unit
        self.status = status
        self.faultThresholdMin = faultThresholdMin
        self.warningThresholdMin = warningThresholdMin
        self.warningThresholdMax = warningThresholdMax
        self.faultThresholdMax = faultThresholdMax
        self.category = category
    }

    public var health: SensorHealth {
        let lower = status.lowercased()
        if lower == "ok" {
            return .ok
        } else if lower == "nc" || lower == "lnc" || lower == "unc" || lower.contains("warn") {
            return .warning
        } else if lower == "cr" || lower == "lcr" || lower == "ucr" || lower == "nr" || lower == "lnr" || lower == "unr" {
            return .critical
        } else {
            return .unknown
        }
    }
}

public enum SensorParser {
    /// Parses `ipmitool sensor` output using the same filtering & column mapping as the original Windows version:
    /// Columns in ipmitool output:
    /// 0: Name | 1: Reading | 2: Unit | 3: Status | 4: LNR | 5: LCR (Fault Min) | 6: LNC (Warn Min) | 7: UNC (Warn Max) | 8: UCR (Fault Max) | 9: UNR
    public static func parse(_ output: String) -> [SensorReading] {
        let normalized = output
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var results: [SensorReading] = []
        var seenIDs: [String: Int] = [:]

        for rawLine in normalized.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = String(rawLine)
            guard line.contains("Temp") || line.contains("RPM") || line.contains("Voltage") || line.contains("Current") else {
                continue
            }

            let columns = line.split(separator: "|", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }

            guard columns.count >= 4 else {
                continue
            }

            let name = columns[0]
            guard !name.isEmpty else { continue }

            let value = columns[1]
            let unit = columns[2]
            let status = columns[3]
            let faultMin = columns.count > 5 ? columns[5] : "na"
            let warnMin = columns.count > 6 ? columns[6] : "na"
            let warnMax = columns.count > 7 ? columns[7] : "na"
            let faultMax = columns.count > 8 ? columns[8] : "na"

            let category = classifyCategory(line: line, name: name, unit: unit)

            let duplicateCount = seenIDs[name, default: 0]
            seenIDs[name] = duplicateCount + 1
            let uniqueID = duplicateCount == 0 ? name : "\(name)#\(duplicateCount)"

            results.append(
                SensorReading(
                    id: uniqueID,
                    name: name,
                    value: value,
                    unit: unit,
                    status: status,
                    faultThresholdMin: faultMin,
                    warningThresholdMin: warnMin,
                    warningThresholdMax: warnMax,
                    faultThresholdMax: faultMax,
                    category: category
                )
            )
        }

        return results
    }

    private static func classifyCategory(line: String, name: String, unit: String) -> SensorCategory {
        if line.contains("RPM") || unit.localizedCaseInsensitiveContains("rpm") || name.localizedCaseInsensitiveContains("fan") {
            return .fan
        }
        if line.contains("Temp") || unit.localizedCaseInsensitiveContains("degrees") {
            return .temperature
        }
        return .power
    }
}
