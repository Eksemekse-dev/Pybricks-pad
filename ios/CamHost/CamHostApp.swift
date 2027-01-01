import SwiftUI
import UIKit

@main
struct PybricksCamApp: App {
    @StateObject private var camera = CameraServer()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            HostScreen()
                .environmentObject(camera)
                .preferredColorScheme(.dark)
                .onAppear {
                    UIApplication.shared.isIdleTimerDisabled = true
                    camera.start()
                }
        }
        .onChange(of: phase) { new in
            // iOS stops the camera in the background.
            if new == .active { camera.start() }
            if new == .background { camera.stop() }
        }
    }
}

struct HostScreen: View {
    @EnvironmentObject private var camera: CameraServer

    var body: some View {
        ZStack {
            CameraPreview(session: camera.session).ignoresSafeArea()
            VStack {
                Text("Kod: \(camera.code)")
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.6), in: Capsule())
                if !camera.addresses.isEmpty {
                    Text("IP: \(camera.addresses.joined(separator: ", "))")
                        .font(.headline.monospacedDigit())
                        .padding(8)
                        .background(.black.opacity(0.6), in: Capsule())
                }
                Spacer()
                HStack {
                    Text(camera.status)
                        .padding(8)
                        .background(.black.opacity(0.6), in: Capsule())
                    Spacer()
                    Button {
                        camera.flip()
                    } label: {
                        Label("Obróć kamerę", systemImage: "arrow.triangle.2.circlepath.camera")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
        }
    }
}
