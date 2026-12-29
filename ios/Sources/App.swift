import SwiftUI
import UIKit

@main
struct PybricksPadApp: App {
    @StateObject private var store = PadStore()
    @StateObject private var manager = HubManager()
    @StateObject private var gamepad = Gamepad()
    @StateObject private var camera = CameraClient()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            PadScreen()
                .environmentObject(store)
                .environmentObject(manager)
                .environmentObject(gamepad)
                .environmentObject(camera)
                .preferredColorScheme(.dark)
                .onAppear {
                    UIApplication.shared.isIdleTimerDisabled = true
                    gamepad.attach(manager)
                    if camera.selected != nil { camera.start() }
                }
        }
        .onChange(of: phase) { new in
            if new != .active {
                manager.releaseAll()
                gamepad.reset()
            }
            if new == .background { camera.stop() }
            if new == .active && camera.selected != nil { camera.start() }
        }
    }
}
