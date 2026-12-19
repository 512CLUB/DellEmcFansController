import Foundation

public struct IPMIToolLocator: Sendable {
    public static let standardSearchPaths: [String] = [
        "/opt/homebrew/bin/ipmitool",
        "/usr/local/bin/ipmitool",
        "/opt/local/bin/ipmitool",
        "/usr/bin/ipmitool"
    ]

    public static func locate(
        customPath: String = "",
        bundleResourceURL: URL? = Bundle.main.resourceURL,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> String? {
        let fm = FileManager.default

        let trimmedCustom = customPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedCustom.isEmpty {
            let expanded = NSString(string: trimmedCustom).expandingTildeInPath
            if fm.isExecutableFile(atPath: expanded) {
                return expanded
            }
        }

        if let resourceURL = bundleResourceURL {
            let bundled = resourceURL.appendingPathComponent("ipmitool").path
            if fm.isExecutableFile(atPath: bundled) {
                return bundled
            }
        }

        for candidate in standardSearchPaths {
            if fm.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }

        if let pathEnv = environment["PATH"] {
            for directory in pathEnv.split(separator: ":") {
                let candidate = URL(fileURLWithPath: String(directory))
                    .appendingPathComponent("ipmitool").path
                if fm.isExecutableFile(atPath: candidate) {
                    return candidate
                }
            }
        }

        return nil
    }
}
