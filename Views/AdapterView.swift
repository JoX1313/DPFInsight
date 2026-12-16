import SwiftUI

struct AdapterView: View {
    let showMonitor: () -> Void
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    @Environment(\.dismiss) private var dismiss
    @AppStorage("transport") private var transport = 0
    @AppStorage("wifiHost") private var host = "192.168.0.10"
    @AppStorage("wifiPort") private var port = "35000"

    var body: some View {
        Form {
            Section {
                Label(LocalizedStringKey(link.state.rawValue),
                      systemImage: link.state == .ready ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right")
                if let active = link.active { Text(active.name).font(.footnote) }
                if link.state == .ready {
                    Text(link.identity).font(.footnote.monospaced())
                    LabeledContent("Napięcie", value: link.voltage)
                    Button("Przejdź do monitora") { showMonitor(); dismiss() }
                }
                if !link.bleReport.isEmpty && !link.busy {
                    ShareLink(item: link.bleReport) {
                        Label("BLE · GATT", systemImage: "square.and.arrow.up")
                    }
                }
                if link.busy {
                    Button("Rozłącz", role: .destructive) { link.disconnect() }
                }
                if [.denied, .network, .bluetooth].contains(link.state),
                   let url = URL(string: UIApplication.openSettingsURLString) {
                    SwiftUI.Link("Ustawienia", destination: url)
                }
            }
            if !link.busy || link.state == .scanning {
                if let saved = link.saved, !link.busy {
                    Section("Ostatni adapter") {
                        Button(saved.name) { connect(saved) }
                        Button("Zapomnij", role: .destructive) { link.forget() }
                    }
                }
                Section {
                    Picker("Połączenie", selection: $transport) {
                        Text("Bluetooth LE").tag(0)
                        Text("Wi-Fi").tag(1)
                    }.pickerStyle(.segmented)
                    .onChange(of: transport) { _, _ in link.stopScanning() }
                    if transport == 0 {
                        if link.state == .scanning { ProgressView("Wyszukiwanie…") }
                        else {
                            Button("Wyszukaj w pobliżu") {
                                model.setDemo(false)
                                link.scan()
                            }
                        }
                        ForEach(link.devices) { device in
                            Button(device.name) { connect(device) }
                        }
                    } else {
                        let device = AdapterLink.networkDevice(host: host, port: port)
                        TextField("IPv4", text: $host).keyboardType(.numbersAndPunctuation)
                        TextField("TCP", text: $port).keyboardType(.numberPad)
                        if device == nil { Text("Podaj lokalny IPv4 i port 1–65535").font(.footnote) }
                        Button("Połącz przez Wi-Fi") { if let device { connect(device) } }.disabled(device == nil)
                    }
                } footer: {
                    Text("Po połączeniu odczyt ruszy automatycznie. Tylko diesle VAG.")
                    Text("Na postoju wybierz swój adapter. Dla Wi-Fi najpierw dołącz do jego sieci.")
                }
            }
            Section {
                Toggle("Ponawiaj połączenie", isOn: $link.automatic)
                Text("Połącz z ostatnim adapterem przy starcie").font(.footnote).foregroundStyle(.secondary)
                NavigationLink("Dziennik lokalny") { EventLog() }
                if !model.demo {
                    Button("Uruchom demo") { link.disconnect(); model.setDemo(true); dismiss() }
                }
            }
        }
        .navigationTitle("Adapter OBD2")
        .onChange(of: link.state) { _, state in
            if state == .ready { showMonitor(); dismiss() }
        }
        .onDisappear { link.stopScanning() }
    }

    private func connect(_ device: Adapter) {
        model.setDemo(false)
        link.connect(device)
    }
}

struct EventLog: View {
    @EnvironmentObject var link: AdapterLink
    var body: some View {
        List {
            if !link.bleReport.isEmpty {
                Section {
                    ShareLink(item: link.bleReport) {
                        Label("BLE · GATT", systemImage: "square.and.arrow.up")
                    }
                    Text(verbatim: link.bleReport)
                        .font(.caption.monospaced()).textSelection(.enabled)
                }
            }
            ForEach(link.log) { event in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(event.time, style: .time)
                        Text(event.command)
                    }.font(.caption.monospaced()).foregroundStyle(.secondary)
                    Text(LocalizedStringKey(event.state.rawValue))
                }
            }
            if !link.log.isEmpty { Button("Wyczyść", role: .destructive) { link.clearLog() } }
        }
        .overlay {
            if link.log.isEmpty && link.bleReport.isEmpty { ContentUnavailableView("Brak wpisów", systemImage: "list.bullet") }
        }
        .navigationTitle("Dziennik lokalny")
    }
}
