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
                FilterDrawing(fill: -1, burning: false, phase: 0)
                    .padding().background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 24))
                Text("Poznaj swój filtr DPF").font(.largeTitle.bold())
                Text("Zobacz, jak zmieniają się ilość sadzy, temperatura i ciśnienie podczas wypalania.")
                    .foregroundStyle(.secondary)
                Text("Test na postoju · tylko VAG Diesel")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button("Uruchom demo") { model.setDemo(true); proceed() }
                    .buttonStyle(PrimaryAction())
                Button("Wybierz adapter") { proceed() }.frame(maxWidth: .infinity)
            }.padding(24).frame(maxWidth: 560)
        }
    }
}

extension Vehicle {
    var displayName: String {
        var label = name.trimmingCharacters(in:.whitespacesAndNewlines)
        for word in [brand,brand.lowercased() == "volkswagen" ? "vw" : brand] where !word.isEmpty {
            if label.lowercased().hasPrefix(word.lowercased() + " ") { label = String(label.dropFirst(word.count + 1)) }
        }
        return brand + " " + label.prefix(1).uppercased() + String(label.dropFirst())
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
        Group {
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
                                Text(v.displayName).foregroundStyle(Color.primary).font(.headline)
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
                Section {
                    Button("Adapter OBD2", systemImage:"antenna.radiowaves.left.and.right") { panel = .adapter }
                    NavigationLink(diagnosticText("Pomoc i wsparcie","Help & support")) { HelpDesk() }
                }
            }
            .navigationTitle("Garaż")
            .toolbar { Button("Ustawienia",systemImage:"gearshape") { panel = .settings } }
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
    @AppStorage("pollMode") private var pace = 0
    @AppStorage("driveActivity") private var activity = false
    @AppStorage("automaticRoad") private var automaticRoad = true
    @AppStorage("backgroundBLE") private var background = false
    @AppStorage("activityFailed") private var failed = false
    @AppStorage("speech") private var speech = false
    @EnvironmentObject var link: AdapterLink
    @AppStorage("appearance") private var appearance = 0
    @EnvironmentObject var model: MonitorModel
    @Binding var panel: Panel?
    var body: some View {
        Form {
                Section("Połączenie") {
                    Picker(diagnosticText("Odświeżanie","Refresh"),selection:$pace) {
                        Text(diagnosticText("Automatyczne","Automatic")).tag(0)
                        Text(diagnosticText("Oszczędne","Eco")).tag(1)
                        Text(diagnosticText("Maksymalna wydajność","Performance")).tag(2)
                    }
                    NavigationLink(diagnosticText("Wydajność adaptera","Adapter performance")) { PerformancePage() }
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
                    Toggle(diagnosticText("Widok wypalania w trybie jazdy","Regeneration layout while driving"),isOn:$automaticRoad)
                    Toggle("Komunikaty głosowe", isOn: $speech)
                    NavigationLink("Jak działa DPF?") { GuideView() }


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

                }
                Section("DPF Insight · 0.10.0") {
                    NavigationLink(diagnosticText("Polityka prywatności","Privacy policy")) { PrivacyPage() }
                    LocalDataControls()
                    Text("Dane pozostają na urządzeniu. Dziennik w pamięci obejmuje 40 ostatnich zdarzeń.")
                }
            }.navigationTitle("Ustawienia")
    }
}

enum StoreDetails {
    static func field(_ key:String) -> String { Bundle.main.object(forInfoDictionaryKey:key) as? String ?? "" }
    static var mail: String { field("SupportEmail") }
    static var publisher: String { field("PublisherName") }
    static func url(_ key:String) -> URL? {
        guard let url = URL(string:field(key)), url.scheme == "https", url.host != nil else { return nil }
        return url
    }
}
struct HelpDesk: View {
    @State private var message = ""
    var body: some View {
        Form {
            Section(diagnosticText("Pierwsze połączenie","Getting started")) {
                Text(diagnosticText("Na postoju podłącz adapter do gniazda OBD2 i włącz zapłon. Wybierz Adapter OBD2 w ustawieniach. Dla Wi-Fi najpierw połącz iPhone’a z siecią adaptera. Zamknij inne aplikacje korzystające z tego samego urządzenia.","Park, connect the adapter and turn the ignition on. Choose OBD2 in Settings. For Wi-Fi, join the adapter network first. Close other apps using this adapter."))
                Text(diagnosticText("Brakuje pomiaru? W Parametrach włącz „Pokaż niedostępne” i dotknij nazwy. Sprawdź też wybrane auto w garażu.","Missing a reading? Enable unavailable signals in Parameters and tap the name. Verify the selected vehicle."))
                NavigationLink("Jak działa DPF?") { GuideView() }
            }
            Section(diagnosticText("Obsługiwane adaptery","Adapters")) {
                Label("vLinker MC+ · Bluetooth LE",systemImage:"checkmark.circle")
                Text(diagnosticText("Odczyty sprawdzone w poprzedniej wersji na dwóch Volkswagenach. Dostęp do sterowników zależy też od samochodu.","Readings tested in the previous version on two Volkswagen vehicles. Access depends on the vehicle.")).font(.footnote)
                Text(diagnosticText("Inne adaptery zgodne z ELM327 przez Bluetooth LE lub lokalne Wi-Fi również mogą działać. Nie potwierdziliśmy wszystkich modeli. Zwykły Bluetooth Classic nie wystarcza.","Other ELM327-compatible BLE and local Wi-Fi adapters may also work. Not all models are verified. Classic Bluetooth alone is insufficient."))
                NavigationLink(diagnosticText("Wydajność adaptera","Adapter performance")) { PerformancePage() }
            }
            Section(diagnosticText("Błędy, pytania i sugestie","Questions and feedback")) {
                Text(diagnosticText("Opisz, co się stało, podaj model adaptera i wersję aplikacji. Pomiń VIN, numer rejestracyjny i dane osobowe.","Include the issue, adapter model and app version. Omit VIN, licence plates and personal details."))
                TextEditor(text:$message).frame(minHeight:85)
                ShareLink(item:"DPF Insight " + StoreDetails.field("CFBundleShortVersionString") + "\n" + message) {
                    Label(diagnosticText("Udostępnij treść zgłoszenia","Share feedback draft"),systemImage:"square.and.arrow.up")
                }.disabled(message.isEmpty)
                if !StoreDetails.mail.isEmpty, let url = URL(string:"mailto:" + StoreDetails.mail) {
                    Text(StoreDetails.mail).textSelection(.enabled)
                    SwiftUI.Link(diagnosticText("Napisz do nas","Email support"),destination:url)
                }
                if let url = StoreDetails.url("SupportURL") { SwiftUI.Link(diagnosticText("Strona wsparcia","Support website"),destination:url) }
            }
            Section { NavigationLink(diagnosticText("Polityka prywatności","Privacy policy")) { PrivacyPage() } }
        }.navigationTitle(diagnosticText("Pomoc i wsparcie","Help & support")).navigationBarTitleDisplayMode(.inline)
    }
}
struct PrivacyPage: View {
    var body: some View {
        let paragraphs = Bundle.main.object(forInfoDictionaryKey:"DPFPolicy") as? [[String]] ?? []
        List {
            if !StoreDetails.publisher.isEmpty { Text(StoreDetails.publisher) }
            ForEach(paragraphs.indices,id:\.self) { i in
                let row = paragraphs[i]
                if row.count == 4 {
                    Section(diagnosticText(row[0],row[2])) { Text(diagnosticText(row[1],row[3])) }
                }
            }
            if !StoreDetails.mail.isEmpty { Text(StoreDetails.mail).textSelection(.enabled) }
            if let url = StoreDetails.url("PrivacyURL") { SwiftUI.Link(diagnosticText("Polityka online","Online privacy policy"),destination:url) }
        }.navigationTitle(diagnosticText("Polityka prywatności","Privacy policy")).navigationBarTitleDisplayMode(.inline)
    }
}
struct PerformancePage: View {
    @EnvironmentObject var link: AdapterLink
    var body: some View {
        List {
            Section(diagnosticText("Odstępy między pomiarami","Measurement intervals")) {
                ForEach([Metric.rpm,.speed,.inlet,.calculated,.pressure]) { metric in
                    let times = (link.live.tracks[metric] ?? []).suffix(25).map { $0.id }
                    let intervals = zip(times.dropFirst(),times).map { Int($0.0.timeIntervalSince($0.1)*1000) }.sorted()
                    LabeledContent { Text(intervals.isEmpty ? "—" : String(intervals[intervals.count/2]) + " ms").monospacedDigit() } label: { Text(metric.info.title) }
                }
                Text(diagnosticText("Typowy odstęp z ostatnich 25 próbek. Skanowanie sterowników może wydłużyć przerwę. Kreska oznacza brak dwóch pomiarów.","Typical interval over up to 25 samples. Scans can interrupt monitoring. A dash means fewer than two samples.")).font(.footnote)
            }
            Section(diagnosticText("Połączenie","Connection")) {
                Text(link.active?.name ?? "—")
                LabeledContent("OBD",value:link.live.bus.rawValue)
                if let ms = link.live.capture.times[.rpm] { LabeledContent(diagnosticText("Najdłuższe zapytanie o obroty","Peak RPM query time"),value:"\(ms) ms") }
                Text(diagnosticText("W razie zrywania połączenia wybierz tryb oszczędny. Wyniki zależą od adaptera i sterownika.","If disconnected often, try Eco mode. Results depend on the adapter and ECU.")).font(.footnote)
            }
        }.navigationTitle(diagnosticText("Wydajność adaptera","Adapter performance")).navigationBarTitleDisplayMode(.inline)
    }
}

struct LocalDataControls: View {
    @EnvironmentObject var link: AdapterLink
    @EnvironmentObject var model: MonitorModel
    @Environment(\.modelContext) private var context
    @Query private var vehicles: [Vehicle]
    @AppStorage("currentVehicle") private var current = ""
    @State private var confirm = false
    @State private var failed = false
    var body: some View {
        Button(diagnosticText("Usuń dane lokalne","Delete local data"),role:.destructive) { confirm = true }
            .disabled(link.live.busyTest)
            .confirmationDialog(diagnosticText("Usunąć garaż, historię, skany i zapisany adapter?","Remove garage, history, scans and saved adapter?"),isPresented:$confirm,titleVisibility:.visible) {
                Button("Usuń",role:.destructive) {
                    link.forget()
                    link.clearLog()
                    do {
                        let fm = FileManager.default
                        let base = URL.applicationSupportDirectory
                        if fm.fileExists(atPath:base.path) {
                            for url in try fm.contentsOfDirectory(at:base,includingPropertiesForKeys:nil) {
                                let key = url.deletingPathExtension().lastPathComponent
                                if url.pathExtension == "json" && key.hasPrefix("DPF-") && (key == "DPF-unassigned" || UUID(uuidString:String(key.dropFirst(4))) != nil) {
                                    try fm.removeItem(at:url)
                                }
                            }
                        }
                        for vehicle in vehicles { context.delete(vehicle) }
                        try context.save()
                        let defaults = UserDefaults.standard
                        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("lastLayout.") || ["wifiHost","wifiPort","pinnedSignals"].contains(key) {
                            defaults.removeObject(forKey:key)
                        }
                        current = ""
                        model.cards = [.inlet,.outlet,.elapsed,.coolant]
                        link.journal = Journal()
                    } catch { context.rollback(); link.journal = Journal(); failed = true }
                }
            } message: { Text(diagnosticText("Tej operacji nie można cofnąć. Pamięć usterek auta pozostanie bez zmian.","Permanent. Vehicle fault memory is unaffected.")) }
            .alert(diagnosticText("Nie udało się usunąć wszystkich danych.","Some data could not be removed."),isPresented:$failed) { Button("OK") {} }
    }
}
