import SwiftUI
import UIKit

struct ControlSettings: View {
    @State var control: PadControl
    @EnvironmentObject private var store: PadStore
    @EnvironmentObject private var manager: HubManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nazwa", text: $control.name)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Nazwa używana w kodzie")
                } footer: {
                    Text("Maks. 16 znaków (polskie litery liczą się podwójnie).")
                }

                Section("Wygląd") {
                    Picker("Rodzaj", selection: $control.kind) {
                        ForEach(ControlKind.allCases) { Text($0.title).tag($0) }
                    }
                    HStack {
                        Text("Rozmiar")
                        Slider(value: $control.scale, in: 0.6...1.6)
                    }
                    HStack {
                        ForEach(Palette.colors.indices, id: \.self) { index in
                            Circle()
                                .fill(Palette.colors[index])
                                .frame(width: 30, height: 30)
                                .overlay(Circle().strokeBorder(.white, lineWidth: control.color % Palette.colors.count == index ? 3 : 0))
                                .onTapGesture { control.color = index }
                        }
                    }
                }

                if control.kind.isSlider {
                    Section("Suwak") {
                        Toggle("Wraca na zero po puszczeniu", isOn: $control.springBack)
                        Toggle("Tylko 0…100", isOn: $control.onlyPositive)
                    }
                }

                Section("Kontroler") {
                    Picker("Sterowanie", selection: $control.input) {
                        Text("Automatycznie").tag(GamepadInput?.none)
                        ForEach(GamepadInput.allCases) { Text($0.title).tag(GamepadInput?.some($0)) }
                    }
                }

                if !manager.hubs.isEmpty {
                    Section {
                        ForEach(manager.hubs) { hub in
                            Toggle(hub.name, isOn: Binding(
                                get: { control.hubs.isEmpty || control.hubs.contains(hub.id) },
                                set: { setHub(hub.id, $0) }))
                        }
                    } header: {
                        Text("Wysyłaj do hubów")
                    } footer: {
                        Text("Domyślnie do wszystkich.")
                    }
                }

                Section {
                    Button("Usuń", role: .destructive) {
                        store.controls.removeAll { $0.id == control.id }
                        dismiss()
                    }
                }
            }
            .navigationTitle("Ustawienia")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") { save() }
                }
            }
        }
    }

    private func setHub(_ id: UUID, _ on: Bool) {
        let all = Set(manager.hubs.map(\.id))
        var chosen = control.hubs.isEmpty ? all : control.hubs
        if on { chosen.insert(id) } else { chosen.remove(id) }
        // An empty set means "all", so the last hub cannot be switched off.
        if chosen.isEmpty { return }
        control.hubs = chosen.isSuperset(of: all) ? [] : chosen
    }

    private func save() {
        guard let index = store.controls.firstIndex(where: { $0.id == control.id }) else { return dismiss() }
        var saved = control
        saved.name = store.uniqueName(control.name.trimmingCharacters(in: .whitespaces), excluding: control.id)
        // Keep the position, which may have changed by dragging.
        saved.x = store.controls[index].x
        saved.y = store.controls[index].y
        store.controls[index] = saved
        dismiss()
    }
}

struct HubsView: View {
    @EnvironmentObject private var manager: HubManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let message = manager.bluetoothMessage {
                    Text(message).foregroundColor(.orange)
                }
                ForEach(manager.hubs) { hub in
                    HubRow(hub: hub)
                }
                Section {
                    Text("Włącz hub (z firmware PhonePad) i dotknij Połącz. Możesz połączyć kilka naraz. Raz połączony hub łączy się potem sam.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Huby")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
        }
        .onAppear { manager.scan() }
        .onDisappear { manager.stopScan() }
    }
}

private struct HubRow: View {
    @ObservedObject var hub: Hub
    @EnvironmentObject private var manager: HubManager

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(hub.name).font(.headline)
                Text(status).font(.caption).foregroundColor(hub.isReady ? .green : .secondary)
            }
            Spacer()
            if hub.isReady {
                Button {
                    hub.isProgramRunning ? manager.stopProgram(hub) : manager.startProgram(hub)
                } label: {
                    Image(systemName: hub.isProgramRunning ? "stop.fill" : "play.fill")
                }
            }
            Button(hub.isWanted ? "Rozłącz" : "Połącz") {
                hub.isWanted ? manager.disconnect(hub) : manager.connect(hub)
            }
        }
        .buttonStyle(.bordered)
    }

    private var status: String {
        if hub.isReady { return hub.isProgramRunning ? "Połączony, program działa" : "Połączony" }
        return hub.isWanted ? "Szukam…" : String(hub.id.uuidString.prefix(8))
    }
}

struct CodeView: View {
    @EnvironmentObject private var store: PadStore
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        let code = CodeGenerator.program(for: store.controls)
        NavigationStack {
            ScrollView([.vertical, .horizontal]) {
                Text(code)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("Kod dla huba")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zamknij") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(copied ? "Skopiowano" : "Kopiuj") {
                        UIPasteboard.general.string = code
                        copied = true
                    }
                }
            }
        }
    }
}
