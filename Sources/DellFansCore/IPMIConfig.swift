import Foundation

public struct IPMIConfig: Codable, Equatable, Sendable {
    public var ip: String
    public var user: String
    public var password: String
    public var encryptionKeyHex: String
    public var cipherSuite: String
    public var customIpmitoolPath: String
    public var autoRefreshEnabled: Bool
    public var autoRefreshIntervalSeconds: Int
    public var allFansSpeed: Int
    public var fanSpeeds: [Int]

    public static let fanCount = 6
    public static let minSpeed = 10
    public static let maxSpeed = 100

    public static let `default` = IPMIConfig(
        ip: "192.168.1.100",
        user: "root",
        password: "calvin",
        encryptionKeyHex: "",
        cipherSuite: "",
        customIpmitoolPath: "",
        autoRefreshEnabled: false,
        autoRefreshIntervalSeconds: 20,
        allFansSpeed: 20,
        fanSpeeds: Array(repeating: 20, count: fanCount)
    )

    public init(
        ip: String = "192.168.1.100",
        user: String = "root",
        password: String = "calvin",
        encryptionKeyHex: String = "",
        cipherSuite: String = "",
        customIpmitoolPath: String = "",
        autoRefreshEnabled: Bool = false,
        autoRefreshIntervalSeconds: Int = 20,
        allFansSpeed: Int = 20,
        fanSpeeds: [Int] = Array(repeating: 20, count: 6)
    ) {
        self.ip = ip
        self.user = user
        self.password = password
        self.encryptionKeyHex = encryptionKeyHex
        self.cipherSuite = cipherSuite
        self.customIpmitoolPath = customIpmitoolPath
        self.autoRefreshEnabled = autoRefreshEnabled
        self.autoRefreshIntervalSeconds = max(3, min(3600, autoRefreshIntervalSeconds))
        self.allFansSpeed = Self.clampSpeed(allFansSpeed)
        if fanSpeeds.count == Self.fanCount {
            self.fanSpeeds = fanSpeeds.map(Self.clampSpeed)
        } else {
            var normalized = fanSpeeds.prefix(Self.fanCount).map(Self.clampSpeed)
            while normalized.count < Self.fanCount {
                normalized.append(20)
            }
            self.fanSpeeds = normalized
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let ip = try container.decodeIfPresent(String.self, forKey: .ip) ?? Self.default.ip
        let user = try container.decodeIfPresent(String.self, forKey: .user) ?? Self.default.user
        let password = try container.decodeIfPresent(String.self, forKey: .password) ?? Self.default.password
        let encryptionKeyHex = try container.decodeIfPresent(String.self, forKey: .encryptionKeyHex) ?? ""
        let cipherSuite = try container.decodeIfPresent(String.self, forKey: .cipherSuite) ?? ""
        let customIpmitoolPath = try container.decodeIfPresent(String.self, forKey: .customIpmitoolPath) ?? ""
        let autoRefreshEnabled = try container.decodeIfPresent(Bool.self, forKey: .autoRefreshEnabled) ?? false
        let autoRefreshIntervalSeconds = try container.decodeIfPresent(Int.self, forKey: .autoRefreshIntervalSeconds) ?? 20
        let allFansSpeed = try container.decodeIfPresent(Int.self, forKey: .allFansSpeed) ?? 20
        let fanSpeeds = try container.decodeIfPresent([Int].self, forKey: .fanSpeeds) ?? Self.default.fanSpeeds

        self.init(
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

    public var trimmedEncryptionKeyHex: String {
        encryptionKeyHex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
    }

    public var trimmedCipherSuite: String {
        cipherSuite.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func clampSpeed(_ value: Int) -> Int {
        min(maxSpeed, max(minSpeed, value))
    }

    public var trimmedIP: String {
        ip.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var trimmedUser: String {
        user.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var webConsoleURL: URL? {
        let host = trimmedIP
        guard !host.isEmpty else { return nil }
        if host.lowercased().hasPrefix("http://") || host.lowercased().hasPrefix("https://") {
            return URL(string: host)
        }
        return URL(string: "https://\(host)")
    }
}

public struct IPMIConfigStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            self.fileURL = appSupport
                .appendingPathComponent("DellEmcFansController", isDirectory: true)
                .appendingPathComponent("config.json")
        }
    }

    public func load() -> IPMIConfig {
        guard let data = try? Data(contentsOf: fileURL) else {
            return .default
        }
        let decoder = JSONDecoder()
        guard let decoded = try? decoder.decode(IPMIConfig.self, from: data) else {
            return .default
        }
        return decoded
    }

    public func save(_ config: IPMIConfig) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(config)
        try data.write(to: fileURL, options: .atomic)
    }
}
