import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct DellEmcFansControllerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("Dell Fans Speed Controller (\(AppViewModel.appVersion))") {
            ContentView(viewModel: viewModel)
        }
        .defaultSize(width: 1020, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("风扇控制") {
                Button("应用全部风扇转速") {
                    viewModel.setAllFans()
                }
                .keyboardShortcut("s", modifiers: [.command])
                .disabled(viewModel.isBusy)

                Button("恢复自动温控模式") {
                    viewModel.resetToAutoMode()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(viewModel.isBusy)

                Divider()

                Button("立即刷新传感器") {
                    viewModel.refreshSensorsNow()
                }
                .keyboardShortcut("r", modifiers: [.command])
                .disabled(viewModel.isRefreshingSensors)

                Button("打开 iDRAC Web 控制台") {
                    viewModel.openWebConsole()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }
        }
    }
}
