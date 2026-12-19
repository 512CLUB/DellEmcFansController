import Foundation

public struct FanPreset: Identifiable, Equatable, Encodable, Sendable {
    public let id: String
    public let name: String
    public let localizedSubtitle: String
    public let speeds: [Int]

    public init(id: String, name: String, localizedSubtitle: String, speeds: [Int]) {
        self.id = id
        self.name = name
        self.localizedSubtitle = localizedSubtitle
        self.speeds = speeds
    }

    public var speedSummary: String {
        speeds.enumerated()
            .map { "F\($0.offset + 1):\($0.element)%" }
            .joined(separator: " ")
    }

    /// Preset fan speed curves matching zzccchen/DellEmcFansController v1.0.2
    public static let builtInPresets: [FanPreset] = [
        FanPreset(
            id: "silent",
            name: "Silent Mode",
            localizedSubtitle: "静音模式",
            speeds: [15, 15, 15, 15, 15, 15]
        ),
        FanPreset(
            id: "one-node-left",
            name: "One Node Mode (L)",
            localizedSubtitle: "单节点模式 (左)",
            speeds: [25, 40, 30, 25, 20, 20]
        ),
        FanPreset(
            id: "one-node-right",
            name: "One Node Mode (R)",
            localizedSubtitle: "单节点模式 (右)",
            speeds: [20, 20, 25, 30, 40, 25]
        ),
        FanPreset(
            id: "two-node-eco",
            name: "Two Node Mode (ECO)",
            localizedSubtitle: "双节点节能模式",
            speeds: [15, 23, 20, 20, 23, 15]
        ),
        FanPreset(
            id: "two-node-125w",
            name: "Two Node Mode (125W)",
            localizedSubtitle: "双节点 125W 模式",
            speeds: [25, 40, 30, 30, 40, 25]
        )
    ]
}
