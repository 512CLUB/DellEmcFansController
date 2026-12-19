import DellFansCore
import Foundation

enum AgentAPI {
    private enum Operation: String, CaseIterable, Encodable {
        case info, sensors, presets, auto
        case setAll = "set-all"
        case setFan = "set-fan"
        case applyPreset = "apply-preset"
    }

    private struct Response: Encodable {
        let apiVersion = 1
        let ok: Bool
        let operation: Operation?
        var operations: [Operation]? = nil
        var sensors: [SensorReading]? = nil
        var presets: [FanPreset]? = nil
        var error: String? = nil
    }

    private struct Failure: Error {
        let code: String
    }

    static func run(_ arguments: [String]) async -> Int32 {
        let operation = arguments.first.flatMap(Operation.init(rawValue:))
        let response: Response
        do {
            guard let operation else { throw Failure(code: "invalid_operation") }
            response = try await execute(operation, arguments: Array(arguments.dropFirst()))
        } catch let failure as Failure {
            response = Response(ok: false, operation: operation, error: failure.code)
        } catch {
            // Keep tool output and connection details out of the API response.
            response = Response(ok: false, operation: operation, error: "ipmi_request_failed")
        }

        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(response)
            try FileHandle.standardOutput.write(contentsOf: data + Data([0x0A]))
            return response.ok ? 0 : 1
        } catch {
            return 1
        }
    }

    private static func execute(_ operation: Operation, arguments: [String]) async throws -> Response {
        let allowsWrite = arguments.first == "--allow-write"
        let operands = allowsWrite ? Array(arguments.dropFirst()) : arguments
        let expectedCount: Int
        switch operation {
        case .setFan: expectedCount = 2
        case .setAll, .applyPreset: expectedCount = 1
        case .info, .sensors, .presets, .auto: expectedCount = 0
        }
        guard operands.count == expectedCount else { throw Failure(code: "invalid_arguments") }

        switch operation {
        case .info:
            return Response(ok: true, operation: operation, operations: Operation.allCases)
        case .presets:
            return Response(ok: true, operation: operation, presets: FanPreset.builtInPresets)
        case .sensors:
            let config = try loadConfig()
            let readings = try await DellFanService().fetchSensors(config: config)
            return Response(ok: true, operation: operation, sensors: readings)
        case .auto, .setAll, .setFan, .applyPreset:
            guard allowsWrite else { throw Failure(code: "write_confirmation_required") }
            try await write(operation, operands: operands)
            return Response(ok: true, operation: operation)
        }
    }

    private static func write(_ operation: Operation, operands: [String]) async throws {
        let service = DellFanService()
        switch operation {
        case .auto:
            try await service.resetToAuto(config: loadConfig())
        case .setAll:
            let percent = try speed(operands[0])
            try await service.setAllFansSpeed(percent: percent, config: loadConfig())
        case .setFan:
            guard let fan = Int(operands[0]), (1...IPMIConfig.fanCount).contains(fan) else {
                throw Failure(code: "invalid_fan_number")
            }
            let percent = try speed(operands[1])
            try await service.setFanSpeed(fanNumber: fan, percent: percent, config: loadConfig())
        case .applyPreset:
            guard let preset = FanPreset.builtInPresets.first(where: { $0.id == operands[0] }) else {
                throw Failure(code: "unknown_preset")
            }
            try await service.applyPreset(preset, config: loadConfig())
        case .info, .presets, .sensors:
            throw Failure(code: "invalid_operation")
        }
    }

    private static func speed(_ argument: String) throws -> Int {
        guard let value = Int(argument), (IPMIConfig.minSpeed...IPMIConfig.maxSpeed).contains(value) else {
            throw Failure(code: "invalid_speed")
        }
        return value
    }

    private static func loadConfig() throws -> IPMIConfig {
        do {
            return try IPMIConfigStore().loadSaved()
        } catch {
            throw Failure(code: "saved_configuration_unavailable")
        }
    }
}
