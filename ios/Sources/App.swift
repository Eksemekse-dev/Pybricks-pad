import SwiftUI
import UIKit

@main
struct PybricksPadApp: App {
    @StateObject private var store = PadStore()
    @StateObject private var manager = HubManager()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            PadScreen()
                .environmentObject(store)
                .environmentObject(manager)
                .preferredColorScheme(.dark)
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        }
        .onChange(of: phase) { new in
            if new != .active { manager.releaseAll() }
        }
    }
}
