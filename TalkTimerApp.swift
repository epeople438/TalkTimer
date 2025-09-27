
import SwiftUI
import AppKit

@main
struct TalkTimerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 720, minHeight: 520)
        }
        .windowStyle(.titleBar)
    }
}
