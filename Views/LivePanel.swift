import SwiftUI

struct LivePanel: View {
    @EnvironmentObject var link: AdapterLink
    @State private var bus = Bus.automatic
    @State private var profile = Layout.automatic
    private var live: LiveSession { link.live }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("ECU", systemImage: "cpu").font(.caption.bold())
                Spacer()
                Text(link.voltage).monospacedDigit()
            }
            if !live.running {
                Text("Test na postoju · tylko VAG Diesel").font(.headline)
                DisclosureGroup(diagnosticText("Ręczny wybór profilu","Manual profile")) {
                Picker("CAN", selection: $bus) {
                    ForEach(Bus.selections, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                .onChange(of: bus) { _, value in
                    profile = value == .can29 ? .standard : .automatic
                }
                HStack {
                    Text("Profil odczytu")
                    Spacer()
                    Picker("Profil odczytu", selection: $profile) {
                        ForEach(Layout.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
                    }.labelsHidden().disabled(bus == .can29)
                }
                }
                if live.phase == .failed {
                    if live.conflict {
                        Label(diagnosticText("Sterownik różni się od zapisanego lub nie podał numeru. Wybierz właściwe auto w garażu albo rozpocznij bez przypisania.","ECU differs or is unidentified. Choose the correct vehicle or start unassigned."),systemImage:"car")
                    } else { Label("Brak zgodnych odczytów", systemImage: "exclamationmark.triangle") }
                }
                Button("Sprawdź kompatybilność") {
                    link.startDiagnostics(bus: bus, layout: profile)
                }.buttonStyle(PrimaryAction())
            } else {
                if live.phase == .probing {
                    ProgressView("Test kompatybilności…")
                    Text(verbatim: live.bus.rawValue).font(.caption.monospaced())
                } else {
                    Label(LocalizedStringKey(live.statusTitle),
                          systemImage: live.status == .active ? "flame.fill" : "gauge.with.dots.needle.50percent")
                        .font(.title3.bold())
                    if let km = live.meanKm {
                        LabeledContent("Średni dystans między regeneracjami · ECU", value: String(km) + " km")
                    }
                    if let minutes = live.meanMinutes {
                        LabeledContent("Średni czas między regeneracjami · ECU", value: String(minutes) + " min")
                    }
                    if let trigger = live.trigger {
                        LabeledContent("Próg regeneracji · PID 8B", value: (trigger/100).formatted(.percent.precision(.fractionLength(0))))
                        ProgressView(value: trigger, total: 100)
                    }
                }
                Text(live.bus.rawValue + " · " + live.profile.rawValue).font(.subheadline.monospaced())
                if !live.part.isEmpty { Text(live.display(.ecu)).font(.caption.monospaced()) }
                LabeledContent("Odczyty", value: String(live.samples.count))
                if live.phase == .running {
                    if live.retryingProfile { ProgressView("Test kompatybilności…") }
                    LabeledContent("DPF", value: String(live.dpfCount))
                        .foregroundStyle(live.dpfCount == 0 ? Color.orange : Color.primary)
                }
                if live.phase == .running && !live.retryingProfile && live.dpfCount == 0 {
                    Button("Sprawdź kompatybilność") {
                        link.stopDiagnostics()
                        link.startDiagnostics(bus: .automatic, layout: .automatic)
                    }
                }
                Button("Zatrzymaj odczyt") { link.pauseReadings() }
            }
            if !live.results.isEmpty {
                DetailShare(text:live.detailedReport)
                DisclosureGroup("Dziennik lokalny") {
                    ForEach(live.results.keys.sorted { $0.rawValue < $1.rawValue }, id: \.self) { cmd in
                        LabeledContent(cmd.rawValue, value: live.results[cmd] ?? "—")
                    }.font(.caption.monospaced())
                }
                ShareLink(item: live.report) {
                    Label("Udostępnij test bez danych pojazdu", systemImage: "square.and.arrow.up")
                }
            }
            Text("Profile VAG wymagają weryfikacji. 29-bit tylko OBD-II.").font(.footnote).foregroundStyle(.secondary)
        }.padding().background(Color(uiColor: .secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 20))
    }
}

private let faultGuide: [String:String] = [
    "P2000":"Sprawność układu magazynowania NOx poniżej progu, bank 1. Zweryfikuj czujniki NOx i szczelność.",
    "P200A":"Nieprawidłowa praca klap kolektora dolotowego, bank 1. Sprawdź mechanizm i jego sterowanie.",
    "P2015":"Sygnał położenia klap dolotu poza zakresem. Sprawdź mechanizm, czujnik i instalację.",
    "P0404":"Sterowanie EGR poza zakresem. Porównaj pozycję zadaną i rzeczywistą.",
    "P0405":"Niski sygnał czujnika położenia EGR A. Sprawdź zasilanie i przewody.",
    "P0406":"Wysoki sygnał czujnika położenia EGR A. Sprawdź zasilanie i przewody.",
    "P0488":"Nieprawidłowe działanie przepustnicy układu EGR. Sprawdź jej ruch i sterowanie.",
    "P0400":"Nieprawidłowy przepływ spalin przez układ recyrkulacji. Sprawdź zawór i kanały EGR.",
    "P2456":"Przerywany sygnał czujnika ciśnienia DPF A. Sprawdź złącze i ciągłość przewodów.",
    "P244A":"Różnica ciśnień na filtrze poniżej oczekiwań. Porównaj odczyt z przepływem spalin.",
    "P244B":"Różnica ciśnień na filtrze powyżej oczekiwań. Sprawdź drożność przewodów i obciążenie filtra.",
    "P246C":"Ograniczony przepływ przez filtr z wymuszonym ograniczeniem mocy. Wymagana diagnostyka serwisowa.",
    "P0544":"Obwód czujnika temperatury spalin 1 w banku 1. Sprawdź przewody i pomiary na zimno.",
    "P2031":"Obwód czujnika temperatury spalin 2 w banku 1. Porównaj wskazania przy zimnym silniku.",
    "P242A":"Obwód czujnika temperatury spalin 3 w banku 1. Sprawdź instalację czujnika.",
    "P2200":"Obwód czujnika NOx w banku 1. Sprawdź zasilanie i komunikację modułu.",
    "P2201":"Sygnał NOx w banku 1 poza zakresem. Porównaj odczyty czujników w diagnostyce SCR.",
    "P20E8":"Ciśnienie reduktora poniżej wymaganego. Sprawdź szczelność i układ zasilania AdBlue.",
    "P20E9":"Ciśnienie reduktora powyżej wymaganego. Sprawdź czujnik i sterowanie pompą AdBlue.",
    "P2263":"Nieprawidłowa praca układu doładowania. Sprawdź dolot i reakcję sterowania turbiny.",
    "P0236":"Sygnał czujnika ciśnienia doładowania A poza zakresem. Porównaj z ciśnieniem atmosferycznym przy wyłączonym silniku.",
    "P0237":"Niski sygnał czujnika ciśnienia doładowania A. Sprawdź zasilanie i przewody.",
    "P0238":"Wysoki sygnał czujnika ciśnienia doładowania A. Sprawdź instalację.",
    "P0117":"Niski sygnał czujnika temperatury płynu. Sprawdź przewody i odczyt na zimno.",
    "P0118":"Wysoki sygnał czujnika temperatury płynu. Sprawdź złącze i odczyt na zimno.",
    "P0335":"Obwód czujnika położenia wału korbowego A. Sprawdź sygnał obrotów i instalację.",
    "P0340":"Obwód czujnika położenia wałka rozrządu A, bank 1. Sprawdź sygnał i przewody.",
    "P0380":"Usterka obwodu podgrzewania A. Sprawdź zasilanie i sterowanie świec żarowych.",
    "P2002":"Skuteczność filtracji DPF poniżej progu. Porównaj ciśnienie i temperatury, sprawdź szczelność wydechu.",
    "P242F":"Ograniczony przepływ przez filtr z powodu popiołu. Sprawdź masę popiołu i pomiar ciśnienia.",
    "P2463":"Sterownik zgłasza nagromadzenie sadzy. Sprawdź obie masy sadzy i historię regeneracji.",
    "P2452":"Obwód czujnika ciśnienia DPF A. Sprawdź przewody, wtyczkę i zasilanie czujnika.",
    "P2453":"Sygnał czujnika ciśnienia DPF A poza oczekiwanym zakresem. Sprawdź drożność przewodów pomiarowych.",
    "P2454":"Zbyt niski sygnał w obwodzie czujnika ciśnienia DPF A. Sprawdź zasilanie i instalację.",
    "P2455":"Zbyt wysoki sygnał czujnika ciśnienia DPF A. Sprawdź obwód elektryczny.",
    "P2458":"Nieprawidłowy czas regeneracji. Porównaj temperatury spalin i zakończenia cykli.",
    "P2459":"Nietypowa częstotliwość regeneracji. Porównaj odstępy w historii i odczyty ciśnienia.",
    "P0401":"Za mały przepływ spalin przez EGR. Sprawdź drożność układu i pomiar przepływu powietrza.",
    "P0402":"Za duży przepływ spalin przez EGR. Sprawdź działanie zaworu i pomiar przepływu powietrza.",
    "P0403":"Obwód sterowania EGR. Sprawdź połączenia elektryczne zaworu.",
    "P0299":"Doładowanie poniżej wartości wymaganej. Sprawdź szczelność dolotu i sterowanie turbosprężarką.",
    "P0234":"Doładowanie powyżej wartości wymaganej. Sprawdź sterowanie turbosprężarką i czujnik ciśnienia.",
    "P0101":"Nietypowy sygnał przepływomierza. Sprawdź filtr powietrza i szczelność dolotu.",
    "P0102":"Niski sygnał przepływomierza. Sprawdź wtyczkę i instalację.",
    "P0103":"Wysoki sygnał przepływomierza. Sprawdź obwód elektryczny.",
    "P0087":"Za niskie ciśnienie paliwa w szynie. Porównaj ciśnienie zadane z rzeczywistym w serwisie.",
    "P0088":"Za wysokie ciśnienie paliwa w szynie. Potrzebna kontrola regulacji ciśnienia.",
    "P0191":"Sygnał czujnika ciśnienia paliwa poza spodziewanym zakresem. Sprawdź pomiar i instalację.",
    "P20EE":"Skuteczność redukcji tlenków azotu w SCR poniżej progu. Sprawdź dozowanie AdBlue i sygnały NOx.",
    "P204F":"Sterownik zgłasza nieprawidłowe działanie układu dozowania reduktora. Sprawdź pozostałe kody SCR.",
    "P0670":"Obwód sterownika świec żarowych. Sprawdź jego zasilanie i komunikację.",
    "P0116":"Nietypowy sygnał czujnika temperatury płynu. Porównaj temperatury przed zimnym rozruchem.",
    "P0128":"Płyn chłodzący nie osiąga oczekiwanej temperatury. Sprawdź termostat i czujnik.",
    "P0562":"Za niskie napięcie instalacji. Sprawdź akumulator, masy i ładowanie.",
    "P0563":"Za wysokie napięcie instalacji. Sprawdź układ ładowania.",
    "P0300":"Wypadanie zapłonów na wielu lub nieokreślonych cylindrach. Sprawdź dodatkowe kody cylindrów.",
    "U0100":"Utrata komunikacji ze sterownikiem silnika. Sprawdź zasilanie i magistralę danych."
]

func diagnosticText(_ pl: String, _ en: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("pl") == true ? pl : en
}

private func explainFault(_ code: String) -> String {
    if code.hasPrefix("P020"), let cylinder = code.last?.wholeNumberValue, (1...8).contains(cylinder) {
        return diagnosticText("Obwód wtryskiwacza. Sprawdź złącze i wiązkę cylindra ","Injector circuit. Check connector and wiring on cylinder ") + String(cylinder)
    }
    if code.hasPrefix("P067") || code.hasPrefix("P030"), let last = code.last, let cylinder = last.wholeNumberValue, (1...8).contains(cylinder) {
        return (code.hasPrefix("P067") ? diagnosticText("Obwód świecy żarowej, cylinder ","Glow plug circuit, cylinder ") : diagnosticText("Wypadanie zapłonów, cylinder ","Misfire, cylinder ")) + String(cylinder)
    }
    if let description = faultGuide[code], Bundle.main.preferredLocalizations.first?.hasPrefix("pl") == true { return description }
    let area = ["P":"Powertrain","C":"Chassis","B":"Body","U":"Network"][String(code.prefix(1))] ?? "OBD"
    return diagnosticText("Brak zweryfikowanego opisu tego kodu. Sprawdź go w dokumentacji producenta dla właściwego sterownika.", area + " · Check the manufacturer’s definition for this ECU.")
}

struct FaultResults: View {
    let scan: FaultScan
    var demo = false
    var body: some View {
        Section("Check Engine") {
            Text(scan.date, format: .dateTime.day().month().hour().minute().second())
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            LabeledContent("MIL", value: scan.lamp.map { $0 ? diagnosticText("Świeci","On") : diagnosticText("Zgaszona","Off") } ?? "—")
            LabeledContent(diagnosticText("Liczba kodów według ECU","ECU code count"), value: scan.count.map { String($0) } ?? "—")
            if let count = scan.count, let codes = scan.groups["03"], count != codes.count {
                Label(diagnosticText("Liczba kodów różni się od odczytu MIL. Powtórz skan.","Code count differs from MIL data. Repeat the scan."), systemImage:"exclamationmark.triangle")
            }
            if !demo {
                ShareLink(item: scan.summary) { Label(diagnosticText("Udostępnij wynik","Share results"), systemImage:"square.and.arrow.up") }
                PDFExport(text:scan.date.formatted() + "\n" + scan.summary)
            }
        }
        if let added = scan.added, let absent = scan.absent {
            Section(diagnosticText("Zmiany kodów zapisanych","Stored code changes")) {
                if added.isEmpty && absent.isEmpty { Text(diagnosticText("Bez zmian od poprzedniego skanu","Unchanged since last scan")) }
                if !added.isEmpty { LabeledContent(diagnosticText("Nowe","New"),value:added.joined(separator:", ")) }
                if !absent.isEmpty { LabeledContent(diagnosticText("Nieobecne w tym odczycie","Absent in this scan"),value:absent.joined(separator:", ")) }
            }
        }
        ForEach(FaultScan.services,id: \.self) { service in
            Section {
                if let codes = scan.groups[service.rawValue] {
                    if codes.isEmpty { Text(diagnosticText("Sterownik zwrócił 0 kodów","ECU returned 0 codes")).foregroundStyle(.secondary) }
                    ForEach(Array(codes.enumerated()),id: \.offset) { pair in
                        VStack(alignment:.leading,spacing:6) {
                            Text(verbatim:pair.element).font(.headline.monospaced()).foregroundStyle(Color.accentInk)
                            Text(explainFault(pair.element)).font(.subheadline)
                            NavigationLink(diagnosticText("Szczegóły i historia","Details and history")) { FaultDetail(code:pair.element,scan:scan,demo:demo) }
                        }.padding(.vertical,4)
                    }
                } else {
                    Text(diagnosticText("Brak wyniku. Sterownik mógł nie obsłużyć zapytania lub odpowiedź była niepełna. Nie wiadomo, czy są tu błędy.","No valid reply. Support or communication may be limited. Fault status unknown.")).foregroundStyle(.secondary)
                }
            } header: {
                Text((service == .stored ? diagnosticText("Zapisane","Stored") : service == .pendingCodes ? diagnosticText("Oczekujące","Pending") : diagnosticText("Trwałe","Permanent")))
            } footer: {
                if scan.groups[service.rawValue]?.isEmpty == false {
                Text(service == .stored ? diagnosticText("Sterownik potwierdził usterkę. Może już nie występować.","Confirmed by the ECU. It may no longer be present.") : service == .pendingCodes ? diagnosticText("Wykryte warunki wymagają dalszej obserwacji.","Conditions detected, awaiting confirmation.") : diagnosticText("Po naprawie sterownik sam sprawdza, czy problem ustąpił.","The ECU verifies the repair through its own tests."))
                }
            }
        }
        if let counts = scan.counters, !counts.isEmpty {
            Section(diagnosticText("Liczniki sterownika","ECU counters")) {
                if let km = counts["0121"] { LabeledContent(diagnosticText("Dystans z kontrolką MIL","Distance with MIL on"),value:String(km) + " km") }
                if let time = counts["014D"] { LabeledContent(diagnosticText("Praca z kontrolką MIL","Run time with MIL on"),value:String(time) + " min") }
                if let km = counts["0131"] { LabeledContent(diagnosticText("Od skasowania kodów","Since codes were cleared"),value:String(km) + " km") }
                if let time = counts["014E"] { LabeledContent(diagnosticText("Praca od skasowania kodów","Run time since clearing"),value:String(time) + " min") }
                if let n = counts["0130"] { LabeledContent(diagnosticText("Rozgrzania od skasowania","Warm-ups since clearing"),value:String(n)) }
            }
        }
        Section("Freeze Frame · 0") {
            if scan.freeze.isEmpty { Text(diagnosticText("Brak dostępnej ramki z chwili usterki","No fault snapshot available")).foregroundStyle(.secondary) }
            ForEach(scan.freeze.keys.sorted(),id: \.self) { key in
                LabeledContent(["ECT":diagnosticText("Płyn chłodzący","Coolant"),"VSS":diagnosticText("Prędkość","Speed"),"LOAD":diagnosticText("Obciążenie","Load")][key] ?? key, value: scan.freeze[key] ?? "—")
            }
        }
        Section { Text(diagnosticText("Zakres obejmuje diagnostykę emisji sterownika silnika. Kod wskazuje obszar do sprawdzenia. Przed wymianą części potwierdź przyczynę w serwisie.","Engine emissions diagnostics only. Verify the cause before replacing parts.")).font(.footnote) }
    }
}

struct EngineInspector: View {
    @EnvironmentObject var link: AdapterLink
    private var live: LiveSession { link.live }
    var body: some View {
        List {
            Section {
                if live.scanning || live.erasing { ProgressView(diagnosticText("Odczyt usterek…","Reading faults…")) }
                else {
                    Button { link.live.rescan = true } label: {
                        Label(diagnosticText("Skanuj tylko silnik","Scan engine only"),systemImage:"arrow.clockwise")
                    }.disabled(live.phase != .running || live.busyTest || live.number(.speed) != 0)
                }
                if live.number(.speed) != 0 { Text(diagnosticText("Skan wymaga potwierdzonego postoju (0 km/h).","Scanning requires a stationary reading (0 km/h).")).font(.footnote) }
                if !live.extendedDone && live.running { ProgressView(diagnosticText("Sprawdzam dostępne parametry…","Checking available signals…")) }
                if live.extendedDone {
                    Label(diagnosticText("Test kanałów zakończony","Signal test finished"),systemImage:"checkmark.circle")
                }

            }
            if let scan = live.scan { FaultResults(scan:scan); ClearPanel() }
            DisclosureGroup(diagnosticText("Źródła pomiarów","Measurement sources")) {
                ForEach(LiveSession.oils + LiveSession.extras,id: \.self) { cmd in
                    if let outcome = live.results[cmd] {
                        let unit = LiveSession.oils.contains(cmd) ? " °C" : " RAW"
                        LabeledContent(cmd.rawValue,value:live.capture.rawValues[cmd].map { $0.formatted(.number.precision(.fractionLength(1))) + unit } ?? outcome)
                    }
                }
                Text(diagnosticText("Pomiary próbne mogą pochodzić z różnych czujników. RAW oznacza niepotwierdzoną jednostkę. Wartości pochodzą z ostatniej próby każdego kanału.","Survey readings can come from different sensors. RAW means units are unverified. Each channel shows its latest test.")).font(.footnote)
            }
        }.navigationTitle(diagnosticText("Diagnostyka silnika","Engine diagnostics")).navigationBarTitleDisplayMode(.inline)
    }
}

struct DetailShare: View {
    let text: String
    var body: some View {
        VStack(alignment:.leading, spacing:5) {
            ShareLink(item:text) { Label(diagnosticText("Udostępnij pełny test","Share full test"), systemImage:"doc.badge.arrow.up") }
            Text(diagnosticText("Zawiera pomiary, kody usterek i odpowiedzi diagnostyczne. Pomija VIN, nazwę auta i identyfikatory sterownika.","Includes measurements, fault codes and diagnostic replies. Excludes VIN, car name and ECU identifiers.")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct DemoFaultView: View {
    private let scan: FaultScan = {
        var item = FaultScan()
        item.lamp = true
        item.count = 1
        item.previousStored = ["P0401"]
        item.groups = ["03":["P2453"],"07":["P0401"],"0A":[]]
        item.counters = ["0121":16,"0131":1924,"0130":42]
        item.freeze = ["DTC":"P2453","RPM":"1840 rpm","VSS":"72 km/h","ECT":"89 °C","LOAD":"54 %"]
        return item
    }()
    var body: some View {
        List {
            Text("DEMO · Symulacja").foregroundStyle(Color.accentInk)
            FaultResults(scan:scan,demo:true)
        }.navigationTitle("OBD-II · DEMO")
    }
}

struct ModuleDemo: View {
    private let sample: VehicleSurvey = {
        var result = VehicleSurvey()
        result.modules = [
            ModuleRead(ModuleRoute.all[0],reply:"5902FF24530009"),
            ModuleRead(ModuleRoute.all[1],reply:"5902FF"),
            ModuleRead(ModuleRoute.all[2],reply:"—NO DATA")
        ]
        result.finished = true
        return result
    }()
    var body: some View {
        List {
            Text(diagnosticText("DEMO · Trzy przykładowe adresy. Żaden odczyt nie pochodzi z auta.","DEMO · Three sample addresses. No actual vehicle readings.")).foregroundStyle(Color.accentInk)
            SurveyRows(item:sample, allowExport:false)
        }.navigationTitle("VAG · DEMO")
    }
}

struct DiagnosticsHome: View {
    @Binding var selected: Metric?
    @Binding var panel: Panel?
    @EnvironmentObject var link: AdapterLink
    @EnvironmentObject var model: MonitorModel
    private var live: LiveSession { link.live }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { ParametersView(selected:$selected) } label: {
                        Label("Parametry",systemImage:"waveform.path.ecg")
                    }
                    if !model.demo && link.state == .ready {
                        NavigationLink(diagnosticText("Zgodność z autem","Vehicle compatibility")) { CompatibilityView() }
                    }
                }
                if model.demo {
                    NavigationLink("OBD-II · DEMO") { DemoFaultView() }
                    NavigationLink("VAG · DEMO") { ModuleDemo() }
                } else {
                    if live.phase == .running {
                        Section {
                            NavigationLink { EngineInspector() } label: {
                                Label(diagnosticText("Silnik i Check Engine","Engine & Check Engine"),systemImage:"engine.combustion")
                            }
                            if let scan = live.scan {
                                Text(diagnosticText("Odczytane grupy","Groups read") + " \(scan.groups.count)/3 · " + diagnosticText("Kody","Codes") + " " + (scan.groups.isEmpty ? "—" : String(Set(scan.groups.values.flatMap { $0 }).count))).font(.subheadline.monospaced())
                                if scan.groups.count < 3 {
                                    Label(diagnosticText("Odczyt częściowy","Partial reading"),systemImage:"exclamationmark.triangle").foregroundStyle(.orange)
                                }
                            }
                        } header: { Text("OBD-II") }
                        Section {
                            if live.scanning || live.rescan {
                                ProgressView(diagnosticText("Odczyt silnika…","Reading engine…"))
                            } else if live.inSurvey || live.wantSurvey {
                                ProgressView(value:Double(live.survey?.modules.count ?? 0),total:Double(ModuleRoute.all.count))
                                Button(diagnosticText("Przerwij skan","Stop scan"),role:.cancel) {
                                    link.live.wantSurvey = false
                                    link.live.abortSurvey = true
                                }
                            } else {
                                Button {
                                    link.live.surveyBlocked = false
                                    link.live.rescan = true
                                    link.live.wantSurvey = live.bus == .can11
                                } label: {
                                    Label(live.bus == .can11 ? diagnosticText("Skanuj silnik i moduły VAG","Scan engine and VAG modules") : diagnosticText("Skanuj silnik","Scan engine"),systemImage:"car.side")
                                }.disabled(live.busyTest || live.number(.speed) != 0)
                                if live.bus != .can11 {
                                    Text(diagnosticText("Skan modułów wymaga CAN 11-bit.","Module scan requires 11-bit CAN."))
                                }
                            }
                            if live.surveyBlocked { Text(diagnosticText("Sprawdź połączenie i potwierdź postój.","Check connection and standstill.")).foregroundStyle(.orange) }
                            if let item = live.survey { SurveyRows(item:item) }
                        } footer: {
                            Text(diagnosticText("Tylko na postoju (0 km/h). Test sprawdza 44 adresy CAN, także dla wyposażenia opcjonalnego. W trakcie skanu monitorowanie jest wstrzymane.","Park first (0 km/h). Tests 44 CAN addresses including optional equipment. Monitoring pauses during a scan."))
                        }
                        if !live.busyTest {
                            Section { DetailShare(text:live.detailedReport) }
                        }
                    } else if link.state == .ready {
                        LivePanel()
                    } else {
                        Button("Adapter OBD2",systemImage:"antenna.radiowaves.left.and.right") { panel = .adapter }
                    }
                    Section {
                        NavigationLink(diagnosticText("Zapisane skany","Saved scans")) { SurveyArchive() }
                        if link.state == .ready && live.phase == .running {
                            NavigationLink(diagnosticText("Ustawienia zaawansowane ECU","Advanced ECU settings")) { ScrollView { LivePanel().padding() } }
                        }
                        if link.journal.writeFailed { Label("Błąd zapisu",systemImage:"exclamationmark.triangle") }
                    }
                }
            }.navigationTitle("Diagnostyka")
        }
    }
}

struct SurveyRows: View {
    let item: VehicleSurvey
    var allowExport = true
    private func title(_ row: ModuleRead) -> String {
        let labels = row.names.components(separatedBy:"|")
        return diagnosticText(labels.first ?? row.id,labels.last ?? row.id)
    }
    var body: some View {
        let unknown = item.modules.filter { $0.codes == nil }
        Text(item.date,style:.time).font(.caption)
        if !item.finished { Text(diagnosticText("Skan niepełny","Partial scan")).foregroundStyle(.orange) }
        LabeledContent(diagnosticText("Odczytane moduły","Modules read"),value:String(item.responses))
        if item.responses > 0 {
            LabeledContent(diagnosticText("Kody w odczytanych modułach","Codes in responding modules"),value:String(item.faults))
        }
        ForEach(item.modules.filter { $0.codes?.isEmpty == false }) { row in
            DisclosureGroup {
                ForEach(Array((row.codes ?? []).enumerated()),id:\.offset) { entry in
                    let code = entry.element
                    let status = UInt8(code.suffix(2),radix:16) ?? 0
                    VStack(alignment:.leading,spacing:6) {
                        Text(code).font(.headline.monospaced())
                        Text(status & 1 != 0 ? diagnosticText("Test zgłasza usterkę","Test failed") : diagnosticText("Wpis w pamięci","Recorded status"))
                        if status & 8 != 0 { Text(diagnosticText("Potwierdzony","Confirmed")) }
                        if status & 4 != 0 { Text(diagnosticText("Oczekujący","Pending")) }
                        Text(explainFault(String(code.prefix(5)))).font(.subheadline)
                    }
                }
            } label: { Label(title(row),systemImage:"exclamationmark.triangle").foregroundStyle(.orange) }
        }
        DisclosureGroup(diagnosticText("Odczytane bez kodów","Read with no codes")) {
            ForEach(item.modules.filter { $0.codes?.isEmpty == true }) { row in Text(title(row)) }
        }
        if !unknown.isEmpty {
            DisclosureGroup(diagnosticText("Bez wyniku","No result") + " (\(unknown.count))") {
                Text(diagnosticText("Adres może być nieużywany, adapter mógł nie otrzymać odpowiedzi lub jej format jest nieobsługiwany. To nie jest lista awarii.","These addresses may be unused, unavailable or unsupported. This is not a fault list.")).font(.footnote)
                ForEach(unknown) { row in LabeledContent(title(row),value:row.note) }
            }
        }
        if allowExport {
        ShareLink(item:item.summary) { Label(diagnosticText("Udostępnij skan","Share scan"),systemImage:"square.and.arrow.up") }
        PDFExport(text:item.summary)
        }
    }
}

struct SurveyArchive: View {
    @EnvironmentObject var link: AdapterLink
    var body: some View {
        List {
            NavigationLink("Raporty") { ReportsView() }
            Section("VAG · UDS") {
                if !link.journal.vehicle.isEmpty, let scans = link.journal.ledger.surveys, scans.count >= 2 {
                    NavigationLink(diagnosticText("Porównaj skany","Compare scans")) { SurveyComparison(scans:scans) }
                }
                ForEach(link.journal.ledger.surveys ?? []) { item in
                    NavigationLink(item.date.formatted(date:.abbreviated,time:.standard)) {
                        List { SurveyRows(item:item) }.navigationTitle("VAG · UDS")
                    }
                }
            }
            Section(diagnosticText("Kopie przed próbą kasowania","Pre-clear backups")) {
                ForEach(link.journal.ledger.clearEvents ?? [],id:\.date) { scan in
                    NavigationLink(scan.date.formatted(date:.abbreviated,time:.standard)) {
                        List { FaultResults(scan:scan) }
                    }
                }
            }
        }.navigationTitle(diagnosticText("Zapisane skany","Saved scans"))
    }
}

struct ClearPanel: View {
    @EnvironmentObject var link: AdapterLink
    @State private var confirm = false
    private var live: LiveSession { link.live }
    var body: some View {
        Section {
            Button(diagnosticText("Skasuj kody emisji","Clear emission codes"),role:.destructive) { confirm = true }
                .disabled(live.busyTest || live.bus != .can11 || live.phase != .running || live.scan?.hasErasable != true || link.journal.writeFailed || live.number(.speed) != 0 || live.number(.rpm) != 0)
                .confirmationDialog(diagnosticText("Skasować pamięć błędów emisji silnika?","Clear engine emission memory?"),isPresented:$confirm,titleVisibility:.visible) {
                    Button(diagnosticText("Zapisz kopię i skasuj","Back up and clear"),role:.destructive) {
                        link.live.eraseRequest = Date()
                    }
                } message: {
                    Text(diagnosticText("Po naprawie. Usunie też dane z chwili błędu i zresetuje testy gotowości emisji. Kody trwałe mogą pozostać. Nie wyłączaj zapłonu.","Only after repair. Clears freeze frames and resets readiness tests. Permanent codes can remain. Keep ignition on."))
                }
            if live.erasing { ProgressView() }
            else if let result = live.clearOutcome {
                Text(result == .acknowledged ? diagnosticText("Sterownik potwierdził polecenie. Sprawdź ponowny odczyt powyżej.","Command acknowledged. Review the new scan above.") : (result == .blocked ? diagnosticText("Operacja zatrzymana. Sprawdź warunki i wykonaj nowy skan.","Operation blocked. Check conditions and scan again.") : diagnosticText("Brak potwierdzenia. Sprawdź ponowny odczyt.","No acknowledgement. Check the new scan.")))
            }
        } header: { Text("OBD-II · 04") } footer: {
            Text(diagnosticText("Wymaga kodów zapisanych lub oczekujących, CAN 11-bit, włączonego zapłonu, wyłączonego silnika i postoju. Dotyczy całej pamięci emisji silnika. Kasowanie nie usuwa przyczyny usterki.","Requires stored or pending codes, 11-bit CAN, ignition on, engine off and vehicle stationary. Clears engine emission memory. Repair the underlying cause first."))
        }
    }
}

import UniformTypeIdentifiers
import UIKit

private struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf,.commaSeparatedText] }
    let bytes: Data
    init(_ bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:bytes)
    }
}

struct PDFExport: View {
    let text: String
    var csv = false
    @State private var document: ExportDocument?
    @State private var exporting = false
    @State private var error = false
    private func render() -> Data {
        let bounds = CGRect(x:0,y:0,width:595,height:842)
        return UIGraphicsPDFRenderer(bounds:bounds).pdfData { page in
            var y: CGFloat = 840
            let body: [NSAttributedString.Key:Any] = [.font:UIFont.systemFont(ofSize:12),.foregroundColor:UIColor.black]
            for line in text.components(separatedBy:"\n") {
                let value = line as NSString
                let h = ceil(value.boundingRect(with:CGSize(width:515,height:800),options:.usesLineFragmentOrigin,attributes:body,context:nil).height) + 10
                if y+h > 795 {
                    page.beginPage()
                    ("DPF Insight   /   OBD2" as NSString).draw(at:CGPoint(x:40,y:36),withAttributes:[.font:UIFont.boldSystemFont(ofSize:21),.foregroundColor:UIColor.black])
                    y = 85
                }
                value.draw(in:CGRect(x:40,y:y,width:515,height:h),withAttributes:body)
                y += h
            }
        }
    }
    var body: some View {
        Button {
            document = ExportDocument(csv ? Data(text.utf8) : render())
            exporting = true
        } label: { Label(csv ? "CSV" : "PDF",systemImage:"square.and.arrow.down") }
        .fileExporter(isPresented:$exporting,document:document,contentType:csv ? .commaSeparatedText : .pdf,defaultFilename:"DPF-Insight") { result in
            if case .failure = result { error = true }
            document = nil
        }.alert("Błąd zapisu",isPresented:$error) { Button("OK") {} }
    }
}

struct CompatibilityView: View {
    @EnvironmentObject var link: AdapterLink
    private var live: LiveSession { link.live }
    private var pending: Bool { live.phase == .probing || (live.phase == .running && !live.extendedDone) }
    var body: some View {
        List {
            Section {
                LabeledContent("Adapter OBD2",value:link.active?.name ?? "—")
                if live.phase == .idle || live.phase == .failed {
                    Button("Sprawdź kompatybilność") { link.startDiagnostics(bus:.automatic,layout:.automatic) }.disabled(link.state != .ready || live.conflict)
                } else if pending { ProgressView("Test kompatybilności…") }
                LabeledContent(diagnosticText("Pomiary DPF","DPF readings"),value:String(live.dpfCount))
                if let scan = live.scan {
                    LabeledContent(diagnosticText("Grupy kodów OBD","OBD code groups"),value:String(scan.groups.count)+"/3")
                } else { Text(diagnosticText("Skan silnika jeszcze niewykonany.","Engine not yet scanned.")) }
                if let item = live.survey {
                    LabeledContent(diagnosticText("Odpowiedzi modułów VAG","VAG module responses"),value:String(item.responses)+" / "+String(item.modules.count))
                } else { Text(diagnosticText("Skan modułów jeszcze niewykonany.","Modules not yet scanned.")) }
            }
            Section(diagnosticText("Co udało się odczytać?","Available readings")) {
                ForEach([Metric.calculated,.measured,.distance,.inlet,.outlet,.pressure,.ash,.ashLimit,.oil,.speed,.rpm]) { m in
                    DisclosureGroup {
                        Text(live.reason(m) ?? diagnosticText("Pomiar dostępny w tej sesji.","Available this session.")).font(.footnote)
                    } label: {
                        HStack {
                            Image(systemName:live.available(m) ? "checkmark.circle.fill" : pending ? "clock" : "minus.circle")
                                .foregroundStyle(live.available(m) ? Color.accentInk : Color.secondary)
                            Text(m.info.title)
                        }
                    }
                }
            }
            Text(diagnosticText("Brak wyniku dotyczy bieżącej sesji. Zgodność zależy od auta, sterownika i adaptera. Dotknij pomiaru, aby poznać szczegóły.","Missing values apply to this session. Coverage depends on vehicle, ECU and adapter. Tap a row for details.")).font(.footnote)
        }.navigationTitle(diagnosticText("Zgodność z autem","Compatibility")).navigationBarTitleDisplayMode(.inline)
    }
}

struct FaultDetail: View {
    let code:String
    let scan:FaultScan
    var demo:Bool
    @EnvironmentObject var link: AdapterLink
    private var occurrences: [Date] {
        let dates = demo || link.journal.vehicle.isEmpty ? [] : link.journal.ledger.reports.compactMap { entry -> Date? in
            guard let item = entry.scan, item.date <= scan.date, item.groups.values.contains(where:{ $0.contains(code) }) else { return nil }
            return item.date
        }
        return Array(Set(dates+[scan.date])).sorted()
    }
    var body: some View {
        List {
            Section(diagnosticText("Znaczenie kodu","Code meaning")) {
                Text(explainFault(code))
                if scan.groups["03"]?.contains(code) == true { Label(diagnosticText("Zapisany","Stored"),systemImage:"tray") }
                if scan.groups["07"]?.contains(code) == true { Label(diagnosticText("Oczekujący","Pending"),systemImage:"clock") }
                if scan.groups["0A"]?.contains(code) == true { Label(diagnosticText("Trwały","Permanent"),systemImage:"lock") }
            }
            if scan.freeze["DTC"] == code {
                Section("Freeze Frame") {
                    ForEach(scan.freeze.keys.sorted(),id:\.self) { key in LabeledContent(key,value:scan.freeze[key] ?? "—") }
                }
            }
            Section(diagnosticText("Odczyty z tym kodem","Scans with this code")) {
                ForEach(occurrences.reversed(),id:\.self) { date in Text(date,format:.dateTime.year().month().day().hour().minute().second()) }
                Text(diagnosticText("Lista obejmuje bieżący wynik i zachowane raporty wybranego auta do tej daty. Nie określa liczby awarii.","Includes this reading and retained reports for the selected vehicle up to this date. This is not a failure count.")).font(.footnote)
            }
        }.navigationTitle(code)
    }
}

struct SurveyComparison: View {
    let scans:[VehicleSurvey]
    @State private var older = 1
    @State private var newer = 0
    var body: some View {
        List {
            Picker(diagnosticText("Wcześniejszy","Previous"),selection:$older) {
                ForEach(scans.indices.filter { $0 > newer },id:\.self) { i in
                    Text(scans[i].date,format:.dateTime.day().month().year().hour().minute().second()).tag(i)
                }
            }
            Picker(diagnosticText("Późniejszy","Later"),selection:$newer) {
                ForEach(scans.indices.filter { $0 < older },id:\.self) { i in
                    Text(scans[i].date,format:.dateTime.day().month().year().hour().minute().second()).tag(i)
                }
            }
            if scans.indices.contains(older), scans.indices.contains(newer) {
                let rows = scans[newer].differences(from:scans[older])
                if rows.isEmpty { Text(diagnosticText("Brak odpowiedzi do porównania.","No responses to compare.")) }
                ForEach(rows) { row in
                    let names = row.name.components(separatedBy:"|")
                    Section(diagnosticText(names.first ?? row.id,names.last ?? row.id)) {
                        if !row.comparable { Text(diagnosticText("Brak wyniku w jednym ze skanów","Missing result in one scan")).foregroundStyle(.secondary) }
                        else {
                            if !row.added.isEmpty { LabeledContent(diagnosticText("Nowe","New"),value:row.added.joined(separator:", ")) }
                            if !row.missing.isEmpty { LabeledContent(diagnosticText("Nieobecne","Absent"),value:row.missing.joined(separator:", ")) }
                            if !row.changed.isEmpty { LabeledContent(diagnosticText("Zmieniony status","Status changed"),value:row.changed.joined(separator:", ")) }
                            if row.added.isEmpty && row.missing.isEmpty && row.changed.isEmpty { Text(diagnosticText("Bez zmian","Unchanged")) }
                        }
                    }
                }
            }
        }.navigationTitle(diagnosticText("Porównaj skany","Compare scans"))
    }
}
