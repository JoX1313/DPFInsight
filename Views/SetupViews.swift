import SwiftUI
import SwiftData

struct WelcomeView: View {
    @EnvironmentObject var model: MonitorModel
    let proceed: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Label("DPF INSIGHT", systemImage: "circle.hexagongrid.fill")
                    .font(.headline).tracking(2).foregroundStyle(Color.accentInk)
                FilterDrawing(fill: 62, burning: false, phase: 0)
                    .padding().background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 24))
                Text("Poznaj swój filtr DPF").font(.largeTitle.bold())
                Text("Zobacz, jak zmieniają się ilość sadzy, temperatura i ciśnienie podczas wypalania.")
                    .foregroundStyle(.secondary)
                Label("Test adaptera i demo", systemImage: "play.circle.fill").font(.headline)
                Text("Test na postoju · tylko VAG Diesel")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button("Uruchom demo") { model.setDemo(true); proceed() }
                    .buttonStyle(PrimaryAction())
                Button("Wybierz adapter") { proceed() }.frame(maxWidth: .infinity)
            }.padding(24).frame(maxWidth: 560)
        }
    }
}

struct GarageView: View {
    @EnvironmentObject var link: AdapterLink
    @Environment(\.modelContext) private var context
    @EnvironmentObject var model: MonitorModel
    @Query(sort: \Vehicle.created) private var vehicles: [Vehicle]
    @AppStorage("currentVehicle") private var current = ""
    @Binding var panel: Panel?
    @State private var pending: Vehicle?
    @State private var failed = false
    var body: some View {
        NavigationStack {
            List {
                if model.demo { Text("Demo korzysta z osobnego, przykładowego pojazdu.").font(.footnote) }
                if vehicles.isEmpty {
                    ContentUnavailableView("Pusty garaż", systemImage: "car.2", description: Text("Dodaj samochód, żeby zapisać jego profil na tym iPhonie."))
                }
                if !current.isEmpty {
                    Button(diagnosticText("Rozpocznij bez przypisania do auta","Start without a vehicle")) { current = "" }
                }
                ForEach(vehicles) { v in
                    Button { current = v.id.uuidString } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(v.brand + " " + v.name).foregroundStyle(Color.primary).font(.headline)
                                if !v.engine.isEmpty { Text(v.engine).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            if current == v.id.uuidString { Image(systemName: "checkmark.circle.fill") }
                        }
                    }.swipeActions {
                        Button("Usuń", role: .destructive) { pending = v }
                    }
                }
                Button("Dodaj pojazd", systemImage: "plus.circle.fill") { panel = .add }
            }
            .navigationTitle("Garaż")
            .confirmationDialog("Usunąć pojazd z garażu?", isPresented: Binding(
                get: { pending != nil }, set: { if !$0 { pending = nil } }
            ), titleVisibility: .visible, presenting: pending) { vehicle in
                Button("Usuń", role: .destructive) {
                    let key = vehicle.id.uuidString
                    let next = vehicles.first { $0.id.uuidString != key }?.id.uuidString
                    let removedID = vehicle.id
                    context.delete(vehicle)
                    do {
                        try context.save()
                        if current == key {
                            link.disconnect()
                            current = next ?? ""
                        }
                        try Journal.removeArchive(for: removedID)
                    } catch { context.rollback(); failed = true }
                }
            }
            .alert("Nie udało się usunąć pojazdu", isPresented: $failed) { Button("OK") {} }
        }
    }
}

struct VehicleForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("currentVehicle") private var current = ""
    @State private var brand = "Volkswagen"
    @State private var name = ""
    @State private var engine = ""
    @State private var failed = false
    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var body: some View {
        Form {
            Picker("Marka", selection: $brand) {
                ForEach(["Volkswagen", "Audi", "Škoda", "SEAT", "Cupra"], id: \.self) { Text($0) }
            }
            TextField("Model i rocznik", text: $name)
            TextField("Silnik lub kod (opcjonalnie)", text: $engine)
            Button("Zapisz i wybierz") {
                let vehicle = Vehicle(brand: brand, name: trimmed, engine: engine)
                context.insert(vehicle)
                do {
                    try context.save()
                    current = vehicle.id.uuidString
                    dismiss()
                } catch { context.rollback(); failed = true }
            }.disabled(trimmed.isEmpty)
        }
        .navigationTitle("Nowy pojazd")
        .alert("Nie udało się zapisać pojazdu", isPresented: $failed) { Button("OK") {} }
    }
}

struct SettingsView: View {
    @AppStorage("driveActivity") private var activity = false
    @AppStorage("backgroundBLE") private var background = false
    @AppStorage("activityFailed") private var failed = false
    @AppStorage("speech") private var speech = false
    @EnvironmentObject var link: AdapterLink
    @AppStorage("appearance") private var appearance = 0
    @EnvironmentObject var model: MonitorModel
    @Binding var panel: Panel?
    var body: some View {
        NavigationStack {
            Form {
                Section("Połączenie") {
                    Button("Adapter OBD2", systemImage: "antenna.radiowaves.left.and.right") { panel = .adapter }
                    Toggle("Tryb demonstracyjny", isOn: Binding(get: { model.demo }, set: { link.disconnect(); model.setDemo($0) }))
                        .tint(Color.accentInk)
                }
                Section("Dynamic Island · CarPlay") {
                    Toggle(diagnosticText("Aktywność na żywo","Live Activity"),isOn:$activity)
                        .onChange(of:activity) { _, enabled in
                            if enabled { DriveActivity.shared.update(link.live) } else { DriveActivity.shared.stop() }
                        }
                    Toggle(diagnosticText("Odczyt Bluetooth LE w tle","Background Bluetooth LE"),isOn:$background)
                    if activity && (failed || !DriveActivity.shared.available) {
                        Text(diagnosticText("Aktywność niedostępna. Sprawdź iOS, uprawnienia i instalację rozszerzenia.","Activity unavailable. Check iOS, permissions and extension installation.")).foregroundStyle(.orange)
                    }
                    Text(diagnosticText("Włącz przed jazdą. iOS 18+ na iPhonie, iOS 26+ na pulpicie CarPlay. Wi-Fi działa na pierwszym planie. iOS może wstrzymać aktualizacje w tle. Kreska oznacza brak świeżych danych.","Enable before driving. iOS 18+ on iPhone, iOS 26+ on CarPlay Dashboard. Wi-Fi is foreground only. Background updates may pause. A dash indicates missing or stale data.")).font(.footnote)
                }
                Section("DPF") {
                    NavigationLink("Próg sadzy") { ReferenceView() }
                        .disabled(link.journal.vehicle.isEmpty || model.demo)
                    Toggle("Komunikaty głosowe", isOn: $speech)
                    NavigationLink("Jak działa DPF?") { GuideView() }
                    NavigationLink("Raporty") { ReportsView() }
                    if link.state == .ready { NavigationLink("Diagnostyka") { ScrollView { LivePanel().padding() } } }
                }
                Section("Wygląd") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        SwiftUI.Link("Język aplikacji", destination: url)
                    }
                    Picker("Motyw", selection: $appearance) {
                        Text("Systemowy").tag(0)
                        Text("Jasny").tag(1)
                        Text("Ciemny").tag(2)
                    }
                    Button("Karty monitora", systemImage: "rectangle.grid.2x2") { panel = .customize }
                }
                Section("DPF Insight · 0.8.0") {
                    Text("Dane pozostają na urządzeniu. Dziennik w pamięci obejmuje 40 ostatnich zdarzeń.")
                }
            }.navigationTitle("Ustawienia")
        }
    }
}
