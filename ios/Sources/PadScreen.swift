import SwiftUI

struct PadScreen: View {
    @EnvironmentObject private var store: PadStore
    @EnvironmentObject private var manager: HubManager
    @EnvironmentObject private var gamepad: Gamepad
    @EnvironmentObject private var camera: CameraClient
    @EnvironmentObject private var buwizz: BuWizzManager
    @State private var editing = false
    @State private var showCamera = false
    /// Only the camera picture, nothing on top of it.
    @State private var fullscreen = false
    @State private var showHubs = false
    @State private var showCode = false
    @State private var selected: PadControl?

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.10, green: 0.12, blue: 0.20), Color(red: 0.03, green: 0.04, blue: 0.08)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            if fullscreen {
                cameraOnly
            } else {
                if let image = camera.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                VStack(spacing: 0) {
                    toolbar
                    GeometryReader { area in
                        ZStack {
                            ForEach(store.controls) { control in
                                if editing {
                                    EditableControl(control: control, area: area.size) { selected = control }
                                } else {
                                    LiveControl(control: control)
                                        // Rebuild when the settings change.
                                        .id("\(control.id)\(control.name)\(control.kind.rawValue)\(control.onlyPositive)")
                                        .position(x: control.x * area.size.width, y: control.y * area.size.height)
                                }
                            }
                        }
                        .frame(width: area.size.width, height: area.size.height)
                        .coordinateSpace(name: "pad")
                    }
                }
            }
        }
        .statusBarHidden(fullscreen)
        .persistentSystemOverlays(fullscreen ? .hidden : .automatic)
        .sheet(isPresented: $showHubs) { HubsView() }
        .sheet(isPresented: $showCode) { CodeView() }
        .sheet(isPresented: $showCamera) { CameraView() }
        .onAppear { updateGamepad() }
        .onChange(of: editing) { _ in updateGamepad() }
        .onReceive(store.$controls) { controls in
            gamepad.controls = editing ? [] : controls
        }
        .sheet(item: $selected) { control in
            ControlSettings(control: control)
        }
    }

    /// The picture fills the screen, a tap brings the pad back.
    /// A game controller keeps working.
    private var cameraOnly: some View {
        Color.black
            .overlay {
                if let image = camera.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Text("Brak obrazu. Dotknij, aby wrócić.")
                        .foregroundColor(.secondary)
                }
            }
            .clipped()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { fullscreen = false }
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            Button {
                showHubs = true
            } label: {
                Label(connected == 0 ? "Huby" : "Huby: \(connected)",
                      systemImage: connected == 0 ? "antenna.radiowaves.left.and.right.slash" : "antenna.radiowaves.left.and.right")
            }
            .tint(connected == 0 ? .gray : .green)

            if let name = gamepad.name {
                Image(systemName: "gamecontroller.fill")
                    .foregroundColor(.green)
                    .accessibilityLabel(name)
            }

            Spacer()

            if camera.image != nil && !editing {
                Button {
                    // Hidden controls cannot be let go, so release them now.
                    manager.releaseAll()
                    fullscreen = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }
                .accessibilityLabel("Kamera na cały ekran")
            }

            Button {
                camera.start()
                showCamera = true
            } label: {
                Label("Kamera", systemImage: camera.image == nil ? "video.slash" : "video.fill")
            }
            .tint(camera.image == nil ? .gray : .green)

            if editing {
                Menu {
                    ForEach(ControlKind.allCases) { kind in
                        Button(kind.title) { add(kind) }
                    }
                } label: {
                    Label("Dodaj", systemImage: "plus")
                }
                .disabled(store.controls.count >= PadProtocol.maxControls)
            }

            Button {
                showCode = true
            } label: {
                Label("Kod", systemImage: "chevron.left.forwardslash.chevron.right")
            }

            Button {
                if !editing { manager.clearAll() }
                editing.toggle()
            } label: {
                Label(editing ? "Gotowe" : "Edytuj", systemImage: editing ? "checkmark" : "slider.horizontal.3")
            }
            .tint(editing ? .orange : .blue)
        }
        .buttonStyle(.bordered)
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var connected: Int { manager.readyCount + (buwizz.isReady ? 1 : 0) }

    private func updateGamepad() {
        gamepad.reset()
        gamepad.controls = editing ? [] : store.controls
    }

    private func add(_ kind: ControlKind) {
        let name = store.uniqueName(kind.isSlider ? "suwak" : "przycisk")
        let control = PadControl(name: name, kind: kind, color: store.controls.count)
        store.controls.append(control)
        selected = control
    }
}

/// In edit mode a control can be dragged around and tapped for its settings.
private struct EditableControl: View {
    let control: PadControl
    let area: CGSize
    let open: () -> Void
    @EnvironmentObject private var store: PadStore
    @State private var drag: CGPoint?

    var body: some View {
        ControlFace(control: control, value: 0)
            .overlay(RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.white.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [6])))
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .gesture(DragGesture(coordinateSpace: .named("pad"))
                .onChanged { drag = $0.location }
                .onEnded { end in
                    drag = nil
                    guard let index = store.controls.firstIndex(where: { $0.id == control.id }) else { return }
                    store.controls[index].x = min(1, max(0, end.location.x / area.width))
                    store.controls[index].y = min(1, max(0, end.location.y / area.height))
                })
            .position(drag ?? CGPoint(x: control.x * area.width, y: control.y * area.height))
    }
}
