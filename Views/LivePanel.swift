import SwiftUI

struct LivePanel: View {
    @EnvironmentObject var link: AdapterLink
    @State private var bus = Bus.automatic
    @State private var profile = Layout.automatic
    private var live: LiveSession { link.live }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("ECU · BETA", systemImage: "cpu").font(.caption.bold())
                Spacer()
                Text(link.voltage).monospacedDigit()
            }
            if !live.running {
                Text("Test na postoju · tylko VAG Diesel").font(.headline)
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
                        }.padding(.vertical,4)
                    }
                } else { Text(diagnosticText("Nie uzyskano prawidłowej listy kodów","No valid code list received")).foregroundStyle(.secondary) }
            } header: {
                Text(service.rawValue + " · " + (service == .stored ? diagnosticText("Zapisane","Stored") : service == .pendingCodes ? diagnosticText("Oczekujące","Pending") : diagnosticText("Trwałe","Permanent")))
            } footer: {
                Text(service == .stored ? diagnosticText("Sterownik potwierdził usterkę. Może już nie występować.","Confirmed by the ECU. It may no longer be present.") : service == .pendingCodes ? diagnosticText("Wykryte warunki wymagają dalszej obserwacji.","Conditions detected, awaiting confirmation.") : diagnosticText("Po naprawie sterownik sam sprawdza, czy problem ustąpił.","The ECU verifies the repair through its own tests."))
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
                if live.scanning { ProgressView(diagnosticText("Odczyt usterek…","Reading faults…")) }
                else {
                    Button { link.live.rescan = true } label: {
                        Label(diagnosticText("Skanuj ponownie","Scan again"),systemImage:"arrow.clockwise")
                    }.disabled(live.phase != .running || live.rescan || live.number(.speed) != 0)
                }
                if live.number(.speed) != 0 { Text(diagnosticText("Skan wymaga potwierdzonego postoju (0 km/h).","Scanning requires a stationary reading (0 km/h).")).font(.footnote) }
                if !live.extendedDone && live.running { ProgressView(diagnosticText("Sprawdzam dostępne parametry…","Checking available signals…")) }
                if live.extendedDone {
                    Label(diagnosticText("Test kanałów zakończony","Signal test finished"),systemImage:"checkmark.circle")
                }
                if !live.results.isEmpty { DetailShare(text:live.detailedReport) }
            }
            if let scan = live.scan { FaultResults(scan:scan) }
            Section(diagnosticText("Źródła pomiarów · test","Measurement sources · test")) {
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
