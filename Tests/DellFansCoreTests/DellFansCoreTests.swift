import DellFansCore
import Foundation
import XCTest

private final class MockCommandExecutor: CommandExecutor, @unchecked Sendable {
    struct RecordedCall: Equatable {
        let executablePath: String
        let arguments: [String]
    }

    private let lock = NSLock()
    private var _calls: [RecordedCall] = []
    private var resultsQueue: [Result<CommandResult, Error>]

    var calls: [RecordedCall] {
        lock.lock()
        defer { lock.unlock() }
        return _calls
    }

    init(results: [Result<CommandResult, Error>] = []) {
        self.resultsQueue = results
    }

    func execute(
        executablePath: String,
        arguments: [String],
        timeoutSeconds: TimeInterval
    ) async throws -> CommandResult {
        let nextResult: Result<CommandResult, Error> = lock.withLock {
            _calls.append(RecordedCall(executablePath: executablePath, arguments: arguments))
            return resultsQueue.isEmpty
                ? .success(CommandResult(exitCode: 0, stdout: "", stderr: ""))
                : resultsQueue.removeFirst()
        }
        return try nextResult.get()
    }
}

final class DellFansCoreTests: XCTestCase {

    func testIPMICommandPayloadsMatchDellSpec() {
        XCTAssertEqual(
            IPMICommand.resetToAuto.payloadArguments,
            ["raw", "0x30", "0x30", "0x01", "0x01"]
        )
        XCTAssertEqual(
            IPMICommand.disableAutoMode.payloadArguments,
            ["raw", "0x30", "0x30", "0x01", "0x00"]
        )
        XCTAssertEqual(
            IPMICommand.setAllFansSpeed(percent: 20).payloadArguments,
            ["raw", "0x30", "0x30", "0x02", "0xff", "0x14"]
        )
        XCTAssertEqual(
            IPMICommand.setAllFansSpeed(percent: 100).payloadArguments,
            ["raw", "0x30", "0x30", "0x02", "0xff", "0x64"]
        )
        XCTAssertEqual(
            IPMICommand.setAllFansSpeed(percent: 5).payloadArguments,
            ["raw", "0x30", "0x30", "0x02", "0xff", "0x0a"],
            "Values below minimum 10% should clamp to 0x0a"
        )

        // Fan 1..6 map to 0x00..0x05
        XCTAssertEqual(
            IPMICommand.setFanSpeed(fanNumber: 1, percent: 15).payloadArguments,
            ["raw", "0x30", "0x30", "0x02", "0x00", "0x0f"]
        )
        XCTAssertEqual(
            IPMICommand.setFanSpeed(fanNumber: 2, percent: 40).payloadArguments,
            ["raw", "0x30", "0x30", "0x02", "0x01", "0x28"]
        )
        XCTAssertEqual(
            IPMICommand.setFanSpeed(fanNumber: 6, percent: 25).payloadArguments,
            ["raw", "0x30", "0x30", "0x02", "0x05", "0x19"]
        )
        XCTAssertEqual(IPMICommand.fetchSensors.payloadArguments, ["sensor"])
    }

    func testPasswordIsRedactedInCommandLineLogs() {
        let config = IPMIConfig(
            ip: "10.0.0.50",
            user: "admin",
            password: "SuperSecretPassword!",
            encryptionKeyHex: "0102030405060708090a0b0c0d0e0f1011121314",
            cipherSuite: "3"
        )
        let fullArgs = IPMICommand.resetToAuto.fullArguments(config: config)
        XCTAssertTrue(fullArgs.contains("-C"))
        XCTAssertTrue(fullArgs.contains("3"))
        XCTAssertTrue(fullArgs.contains("-y"))
        XCTAssertTrue(fullArgs.contains("0102030405060708090a0b0c0d0e0f1011121314"))

        let redacted = IPMICommand.resetToAuto.redactedCommandLine(
            executablePath: "/opt/homebrew/bin/ipmitool",
            config: config
        )
        XCTAssertFalse(redacted.contains("SuperSecretPassword!"))
        XCTAssertFalse(redacted.contains("0102030405060708090a0b0c0d0e0f1011121314"))
        XCTAssertTrue(redacted.contains("-C 3"))
        XCTAssertTrue(redacted.contains("-y ******"))
        XCTAssertTrue(redacted.contains("-P ******"))
        XCTAssertTrue(redacted.hasPrefix("ipmitool -I lanplus -C 3 -y ****** -H 10.0.0.50 -U admin -P ******"))
    }

    func testBuiltInPresetsMatchOriginalWindowsValues() {
        let presets = FanPreset.builtInPresets
        XCTAssertEqual(presets.count, 5)
        XCTAssertEqual(presets[0].speeds, [15, 15, 15, 15, 15, 15])
        XCTAssertEqual(presets[1].speeds, [25, 40, 30, 25, 20, 20])
        XCTAssertEqual(presets[2].speeds, [20, 20, 25, 30, 40, 25])
        XCTAssertEqual(presets[3].speeds, [15, 23, 20, 20, 23, 15])
        XCTAssertEqual(presets[4].speeds, [25, 40, 30, 30, 40, 25])
    }

    func testSensorParserExtractsRelevantSensorsAndThresholds() {
        let sampleOutput = """
        Inlet Temp       | 22.000     | degrees C  | ok    | na        | -7.000    | 3.000     | 42.000    | 47.000    | na
        Exhaust Temp     | 36.000     | degrees C  | ok    | na        | na        | na        | 70.000    | 75.000    | na
        Temp             | 48.000     | degrees C  | nc    | na        | 3.000     | 8.000     | 85.000    | 90.000    | na
        Fan1 RPM         | 3600.000   | RPM        | ok    | na        | 360.000   | 600.000   | na        | na        | na
        Current 1        | 0.800      | Amps       | ok    | na        | na        | na        | 6.000     | 7.000     | na
        Voltage 1        | 232.000    | Volts      | cr    | na        | 190.000   | 200.000   | 250.000   | 260.000   | na
        Intrusion        | 0x0        | discrete   | 0x0100| na        | na        | na        | na        | na        | na
        Malformed Temp Line Only
        """

        let readings = SensorParser.parse(sampleOutput)
        XCTAssertEqual(readings.count, 6)

        XCTAssertEqual(readings[0].name, "Inlet Temp")
        XCTAssertEqual(readings[0].value, "22.000")
        XCTAssertEqual(readings[0].unit, "degrees C")
        XCTAssertEqual(readings[0].status, "ok")
        XCTAssertEqual(readings[0].faultThresholdMin, "-7.000")
        XCTAssertEqual(readings[0].warningThresholdMin, "3.000")
        XCTAssertEqual(readings[0].warningThresholdMax, "42.000")
        XCTAssertEqual(readings[0].faultThresholdMax, "47.000")
        XCTAssertEqual(readings[0].category, .temperature)
        XCTAssertEqual(readings[0].health, .ok)

        XCTAssertEqual(readings[2].health, .warning)
        XCTAssertEqual(readings[3].category, .fan)
        XCTAssertEqual(readings[4].category, .power)
        XCTAssertEqual(readings[5].category, .power)
        XCTAssertEqual(readings[5].health, .critical)
    }

    func testDellFanServiceExecutesDisableAutoBeforeSettingFans() async throws {
        let executor = MockCommandExecutor()
        let service = DellFanService(
            executor: executor,
            locator: { _ in "/opt/homebrew/bin/ipmitool" }
        )
        let config = IPMIConfig(ip: "192.168.1.100", user: "root", password: "calvin")

        try await service.setAllFansSpeed(percent: 30, config: config)

        XCTAssertEqual(executor.calls.count, 2)
        XCTAssertEqual(
            executor.calls[0].arguments,
            ["-I", "lanplus", "-H", "192.168.1.100", "-U", "root", "-P", "calvin", "raw", "0x30", "0x30", "0x01", "0x00"]
        )
        XCTAssertEqual(
            executor.calls[1].arguments,
            ["-I", "lanplus", "-H", "192.168.1.100", "-U", "root", "-P", "calvin", "raw", "0x30", "0x30", "0x02", "0xff", "0x1e"]
        )
    }

    func testApplyPresetDisablesAutoOnceThenSetsSixFans() async throws {
        let executor = MockCommandExecutor()
        let service = DellFanService(
            executor: executor,
            locator: { _ in "/opt/homebrew/bin/ipmitool" }
        )
        let config = IPMIConfig(ip: "192.168.1.100", user: "root", password: "calvin")
        let ecoPreset = FanPreset.builtInPresets[3] // [15, 23, 20, 20, 23, 15]

        try await service.applyPreset(ecoPreset, config: config)

        XCTAssertEqual(executor.calls.count, 7)
        XCTAssertEqual(Array(executor.calls[0].arguments.suffix(5)), ["raw", "0x30", "0x30", "0x01", "0x00"])
        XCTAssertEqual(Array(executor.calls[1].arguments.suffix(6)), ["raw", "0x30", "0x30", "0x02", "0x00", "0x0f"])
        XCTAssertEqual(Array(executor.calls[2].arguments.suffix(6)), ["raw", "0x30", "0x30", "0x02", "0x01", "0x17"])
        XCTAssertEqual(Array(executor.calls[3].arguments.suffix(6)), ["raw", "0x30", "0x30", "0x02", "0x02", "0x14"])
        XCTAssertEqual(Array(executor.calls[4].arguments.suffix(6)), ["raw", "0x30", "0x30", "0x02", "0x03", "0x14"])
        XCTAssertEqual(Array(executor.calls[5].arguments.suffix(6)), ["raw", "0x30", "0x30", "0x02", "0x04", "0x17"])
        XCTAssertEqual(Array(executor.calls[6].arguments.suffix(6)), ["raw", "0x30", "0x30", "0x02", "0x05", "0x0f"])
    }

    func testServiceThrowsWhenIpmitoolMissing() async {
        let executor = MockCommandExecutor()
        let service = DellFanService(executor: executor, locator: { _ in nil })

        do {
            try await service.resetToAuto(config: .default)
            XCTFail("Expected ipmitoolNotFound error")
        } catch let error as IPMIServiceError {
            XCTAssertEqual(error, .ipmitoolNotFound)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testConfigStoreRoundTripAndWebConsoleURL() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DellEmcFansControllerTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = IPMIConfigStore(fileURL: tempDir.appendingPathComponent("config.json"))
        let saved = IPMIConfig(
            ip: "192.168.10.25",
            user: "idrac",
            password: "secret",
            customIpmitoolPath: "/opt/homebrew/bin/ipmitool",
            autoRefreshEnabled: true,
            autoRefreshIntervalSeconds: 10,
            allFansSpeed: 35,
            fanSpeeds: [15, 20, 25, 30, 35, 40]
        )

        try store.save(saved)
        let loaded = store.load()
        XCTAssertEqual(loaded, saved)
        XCTAssertEqual(loaded.webConsoleURL?.absoluteString, "https://192.168.10.25")
    }
}
