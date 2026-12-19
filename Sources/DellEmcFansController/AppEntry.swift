import Darwin
import Foundation

@main
struct AppEntry {
    @MainActor
    static func main() async {
        let arguments = CommandLine.arguments.dropFirst()
        guard arguments.first == "--api" else {
            DellEmcFansControllerApp.main()
            return
        }
        exit(await AgentAPI.run(Array(arguments.dropFirst())))
    }
}
