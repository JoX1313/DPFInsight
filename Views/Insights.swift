import SwiftUI
import Charts

let chartMetrics: [Metric] = [.calculated,.measured,.ash,.inlet,.outlet,.surface,.pressure,.oil,.coolant,.rpm,.speed,.voltage,.egrA,.egrB,.powerLoad,.mapAir,.airFlow,.rail,.rate,.distance,.duration]

struct HistoryView: View {
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    @State private var days = 30
    @State private var metric = Metric.calculated
    @State private var confirm = false
    @State private var session: UUID?
    private var book: Ledger {
        if model.demo { return Ledger.demo }
        if link.journal.vehicle.isEmpty, let session { return link.journal.ledger.session(session) }
        return link.journal.visible
    }
    var body: some View {
        let data = book
        let date = Date().addingTimeInterval(-Double(days)*86400)
        let items = data.cycles.filter { $0.start >= date }
        NavigationStack {
            List {
                if model.demo { Text("Stałe dane demonstracyjne. Symulacja nie zapisuje historii.") }
                if !model.demo && link.journal.vehicle.isEmpty {
                    Picker(diagnosticText("Sesja","Session"),selection:$session) {
                        Text(diagnosticText("Ostatnia sesja","Latest session")).tag(nil as UUID?)
                        ForEach(data.reports.filter { $0.profile != nil }) { item in
                            Text((item.profile ?? "") + " · " + item.date.formatted(date:.abbreviated,time:.standard)).tag(Optional(item.id))
                        }
                    }
                    Text(diagnosticText("Każde połączenie ma osobną historię. Wybierz auto w garażu, aby śledzić wiele tras. Starsze nieprzypisane pomiary pominięto.","Connections are isolated. Select a garage vehicle for multi-trip history. Legacy unassigned points are excluded.")).font(.caption)

                }
                if link.journal.writeFailed { Label("Błąd zapisu", systemImage: "exclamationmark.triangle") }
                Picker("Historia", selection: $days) {
                    Text("7 d").tag(7)
                    Text("30 d").tag(30)
                    Text("365 d").tag(365)
                }.pickerStyle(.segmented)
                Section {
                    NavigationLink { TripIndex(trips:data.trips(after:date)) } label: {
                        Label(diagnosticText("Odtwórz przejazd","Replay trip"),systemImage:"play.circle")
                    }
                    NavigationLink { CycleAnalysis(book:data) } label: {
                        Label(diagnosticText("Analiza DPF","DPF analysis"),systemImage:"chart.xyaxis.line")
                    }
                }
                if !model.demo, session == nil, let now = link.journal.current {
                    NavigationLink { CycleView(event: now, running: true) } label: {
                        Label("Trwa wypalanie", systemImage: "flame.fill")
                    }
                }
                if let rate = data.sootRate {
                    Section {
                        LabeledContent(diagnosticText("Przyrost sadzy","Soot accumulation"),value:rate.formatted(.number.precision(.fractionLength(2))) + " g/100 km")
                        Text(diagnosticText("Ostatni ciągły odcinek tej sesji bez regeneracji, od 10 do około 50 km.","Latest continuous segment without regeneration in this session, 10 to about 50 km.")).font(.caption)
                    }
                }
                Section("Historia") {
                    LabeledContent("Zakończona", value: String(items.filter { $0.result == "Zakończona" }.count))
                    LabeledContent("Prawdopodobnie przerwana", value: String(items.filter { $0.result == "Prawdopodobnie przerwana" }.count))
                    LabeledContent("Niepełne dane", value: String(items.filter { $0.result == "Niepełne dane" }.count))

                }
                Section {
                    Picker("Parametry", selection: $metric) {
                        ForEach(chartMetrics) { m in
                            Text(m.info.title).tag(m)
                        }
                    }
                    if metric == .distance || metric == .duration {
                        Text(diagnosticText("Tylko pełne cykle z zaobserwowanym początkiem","Complete cycles with an observed start only")).font(.caption)
                    }
                    TrendChart(book: data, since: date, metric: metric)
                }
                Section("Regeneracje") {
                    if items.isEmpty { Text("Brak wpisów").foregroundStyle(.secondary) }
                    ForEach(items) { event in
                        NavigationLink { CycleView(event:event,samples:data.points.filter { event.session != nil && $0.session == event.session && $0.date >= event.start && $0.date <= event.end }) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(LocalizedStringKey(event.result)).font(.headline)
                                Text(event.start, format: .dateTime.day().month().hour().minute())
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if !model.demo {
                    Section {
                        NavigationLink { ReportsView() } label: {
                            LabeledContent("Raporty", value: String(data.reports.count))
                        }
                        if link.journal.vehicle.isEmpty {
                            Text(diagnosticText("Wyczyszczenie usunie wszystkie sesje bez przypisanego auta.","Clearing removes all unassigned sessions.")).font(.footnote)
                        }
                        Button("Wyczyść", role: .destructive) { confirm = true }
                            .disabled(link.live.running)
                    }
                }
            }
            .confirmationDialog("Wyczyścić historię i raporty?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Usuń", role: .destructive) { link.journal.clear() }
            }
            .onChange(of:link.journal.vehicle) { _,_ in session = nil }
            .navigationTitle("Historia")
        }
    }
}

struct PlotPoint: Identifiable {
    let id: UUID
    let time: Date
    let value: Double
}

struct TrendChart: View {
    let book: Ledger
    let since: Date
    let metric: Metric
    private var points: [PlotPoint] {
        if metric == .distance || metric == .duration {
            return book.complete.reversed().compactMap { event -> PlotPoint? in
                guard event.start >= since else { return nil }
                let value: Double? = metric == .distance ? event.interval : event.minutes
                guard let value else { return nil }
                return PlotPoint(id: event.id, time: event.start, value: value)
            }
        }
        return book.points.compactMap { p -> PlotPoint? in
            guard p.date >= since else { return nil }
            let value: Double?
            switch metric {
            case .calculated: value = p.soot
            case .ash: value = p.ash
            case .inlet: value = p.temperature
            default: value = p.additional?[metric.rawValue]
            }
            guard let value else { return nil }
            return PlotPoint(id: p.id, time: p.date, value: value)
        }
    }
    var body: some View {
        let values = points
        if let low = values.map({$0.value}).min(), let high = values.map({$0.value}).max() {
            VStack(alignment: .leading) {
                let range = low == high ? String(format: "%.2f", locale: Locale.current, low) :
                    String(format: "%.2f – %.2f", locale: Locale.current, low, high)
                Text(range + " " + metric.info.unit + "  ·  n = " + String(values.count))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                if values.count == 1, let point = values.first {
                    Text(point.time, format: .dateTime.day().month().hour().minute().second())
                        .font(.subheadline.monospacedDigit())
                } else {
                Chart(values) { point in
                    PointMark(x: .value("Time", point.time), y: .value("Value", point.value))
                        .foregroundStyle(Color.accentInk).symbolSize(18)
                }.chartYScale(domain: (low - max(0.1, (high-low)*0.1))...(high + max(0.1, (high-low)*0.1)))
                    .frame(height: 165)
                }
            }
        } else { Text("Brak wpisów").foregroundStyle(.secondary) }
    }
}

struct CycleView: View {
    let event: Cycle
    var running = false
    var samples = [ReadingPoint]()
    @ViewBuilder func row(_ key: LocalizedStringKey, _ number: Double?, _ unit: String) -> some View {
        if let number { LabeledContent(key, value: "≈ " + number.formatted(.number.precision(.fractionLength(1))) + " " + unit) }
    }
    var body: some View {
        List {
            Label(LocalizedStringKey(event.kind), systemImage: "flame")
            Text(LocalizedStringKey(running ? "Trwa wypalanie" : event.result))
            Text(event.start, format: .dateTime.day().month().year().hour().minute())
            Text(event.end, format: .dateTime.day().month().year().hour().minute())
            row("Czas obserwacji", event.minutes, "min")
            row("Dystans", event.travelled, "km")
            row("Od regeneracji", event.interval, "km")
            row("Sadza · start", event.initial, "g")
            row("Sadza · koniec", event.final, "g")
            row("Przed filtrem", event.peak, "°C max")
            if let first = event.initial, let last = event.final {
                row(LocalizedStringKey(diagnosticText("Spadek sadzy w obserwacji","Observed soot drop")),first-last,"g")
            }
            if samples.count > 1 {
                Section("Sadza obliczona") {
                    Chart(samples) { sample in
                        if let grams = sample.soot {
                            PointMark(x:.value("t",sample.date),y:.value("g",grams)).foregroundStyle(Color.accentInk)
                        }
                    }.frame(height:160)
                }
            }
            if !event.observedStart { Text("Początek nieznany").foregroundStyle(.secondary) }
        }.navigationTitle("Regeneracje").navigationBarTitleDisplayMode(.inline)
    }
}

struct ReportsView: View {
    @EnvironmentObject var link: AdapterLink
    var body: some View {
        List {
            if link.journal.writeFailed { Label("Błąd zapisu", systemImage: "exclamationmark.triangle") }
            if link.journal.ledger.reports.isEmpty { Text("Brak wpisów") }
            ForEach(link.journal.ledger.reports) { report in
                NavigationLink {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if let detail = report.detail { DetailShare(text:detail) }
                            if let scan = report.scan {
                                NavigationLink("Check Engine") { List { FaultResults(scan:scan) }.navigationTitle("OBD-II") }
                            }
                            ShareLink(item: report.text) { Label("Udostępnij test bez danych pojazdu", systemImage: "square.and.arrow.up") }
                            Text(verbatim: report.text).font(.caption.monospaced()).textSelection(.enabled)
                        }.padding()
                    }.navigationTitle("Raporty")
                } label: {
                    if let profile = report.profile { Text(profile).font(.caption.monospaced()) }
                    Text(report.date, format: .dateTime.day().month().year().hour().minute().second())
                }
            }
        }.navigationTitle("Raporty")
    }
}

struct GuideView: View {
    var body: some View {
        List {
            Section("Regeneracje") {
                ForEach(["Regeneracja pasywna", "Regeneracja aktywna", "Prawdopodobna regeneracja", "Regeneracja serwisowa", "Niepełne dane"], id: \.self) { name in
                    DisclosureGroup(LocalizedStringKey(name)) {
                        Text(LocalizedStringKey("guide." + name)).foregroundStyle(.secondary)
                    }
                }
            }
            Section("DPF") {
                ForEach([Metric.calculated,.measured,.ash,.load,.pressure,.interrupted,.duration]) { m in
                    DisclosureGroup { Text(m.info.detail).foregroundStyle(.secondary) } label: { Text(m.info.title) }
                }
            }
            Section { Text("guide.estimate") }
        }.navigationTitle("Jak działa DPF?")
    }
}

struct RoadView: View {
    @AppStorage("automaticRoad") private var automatic = true
    private var rpm: Double? { model.demo ? model.frame.speed*21 : link.live.number(.rpm) }
    private var autoActive: Bool { automatic && (model.demo ? model.frame.burning : link.live.burning) }
    @AppStorage("roadLayout") private var layout = 0
    private var dashboard: [Metric] {
        switch (model.demo ? model.frame.burning : link.live.burning) && automatic ? 3 : layout {
        case 1: return [.rpm,.speed,.oil,.coolant,.powerLoad,.pedal]
        case 2: return Array(model.cards.prefix(8))
        case 3: return [.duration,.calculated,.inlet,.outlet,.pressure,.distance]
        default: return [.calculated,.inlet,.distance,.pressure,.outlet,.duration]
        }
    }
    @EnvironmentObject var link: AdapterLink
    @EnvironmentObject var model: MonitorModel
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    if model.demo { Text("DEMO · Symulacja").foregroundStyle(Color.amber) }
                    if !model.demo && (link.state != .ready || link.live.phase != .running || link.live.busyTest) {
                        Text(LocalizedStringKey(link.state.rawValue))
                    } else {
                        Text(LocalizedStringKey(model.demo ? (model.frame.burning ? "Trwa wypalanie" : "Jazda bez wypalania") : link.live.statusTitle))
                            .font(.title.bold()).foregroundStyle(Color.amber)
                        if !autoActive {
                        Picker("",selection:$layout) {
                            Text("DPF").tag(0)
                            Text(diagnosticText("Silnik","Engine")).tag(1)
                            Text(diagnosticText("Moje karty","My cards")).tag(2)
                        }.pickerStyle(.segmented)
                        }
                        if layout == 1 && !autoActive, let rpm {
                            Gauge(value:min(7000,max(0,rpm)),in:0...7000) { Text("RPM") }
                                .tint(Color.amber).animation(.linear(duration:0.16),value:rpm)
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 136))], spacing: 16) {
                            ForEach(dashboard) { metric in
                                VStack(spacing: 6) {
                                    MetricValue(metric: metric).font(.system(size: 38, weight: .semibold, design: .rounded))
                                    Text(metric.info.title).font(.subheadline).foregroundStyle(.secondary)
                                    if layout == 2 && !autoActive && !model.demo {
                                        Chart(link.live.tracks[metric] ?? []) { point in
                                            LineMark(x:.value("t",point.id),y:.value("y",point.value))
                                        }.chartXAxis(.hidden).chartYAxis(.hidden).frame(height:34).foregroundStyle(Color.amber)
                                    }
                                }.frame(maxWidth:.infinity,minHeight:94)
                            }
                        }
                    }
                }.padding()
            }.navigationTitle("Tryb jazdy").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Zamknij") { dismiss() } }
        }.preferredColorScheme(.dark)
    }
}

struct ReferenceView: View {
    @EnvironmentObject var link: AdapterLink
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    var body: some View {
        Form {
            Section {
                TextField("g", text: $input).keyboardType(.decimalPad)
                let value = Double(input.replacingOccurrences(of: ",", with: "."))
                Button("Zapisz i wybierz") {
                    let snapshot = link.live
                    link.journal.calibrate(value, live: snapshot)
                    dismiss()
                }.disabled(!(1.0...1000.0).contains(value ?? 0))
                Button("Auto") {
                    let snapshot = link.live
                    link.journal.calibrate(nil, live: snapshot)
                    dismiss()
                }
            } footer: { Text("guide.reference") }
        }
        .navigationTitle("Próg sadzy")
        .onAppear {
            if let grams = link.journal.ledger.referenceGrams { input = String(grams) }
        }
    }
}

struct TripIndex: View {
    let trips: [Trip]
    var body: some View {
        List {
            if trips.isEmpty { Text(diagnosticText("Potrzebne są co najmniej dwa pomiary z jednego połączenia.","Two samples from the same connection are required.")) }
            ForEach(trips) { trip in
                NavigationLink { Playback(trip:trip) } label: {
                    VStack(alignment:.leading,spacing:4) {
                        Text(trip.start,format:.dateTime.day().month().year().hour().minute())
                        Text(String(trip.samples.count)+diagnosticText(" pomiarów"," samples")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle(diagnosticText("Przejazdy","Trips"))
    }
}
struct Playback: View {
    let trip: Trip
    @State private var index = 0
    @State private var playing = false
    @State private var rate = 1
    @Environment(\.scenePhase) private var phase
    private var point: ReadingPoint { trip.samples[index] }
    private func reading(_ value:Double?,_ unit:String) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(0...2)))+" "+unit
    }
    var body: some View {
        List {
            Section {
                Text(point.date,format:.dateTime.day().month().hour().minute().second()).font(.title2.monospacedDigit())
                Chart {
                    ForEach(trip.samples) { sample in
                        if let grams = sample.soot {
                            PointMark(x:.value("t",sample.date),y:.value("g",grams))
                                .foregroundStyle(sample.duringRegen == true ? Color.orange : Color.secondary)
                        }
                    }
                    RuleMark(x:.value("t",point.date)).foregroundStyle(Color.accentInk)
                }.frame(height:145).chartYScale(domain:.automatic(includesZero:false))
                Text(diagnosticText("Sadza w gramach · pomarańczowe punkty oznaczają obserwowaną regenerację.","Soot in grams · orange points indicate observed regeneration.")).font(.caption).foregroundStyle(.secondary)
                Slider(value:Binding(get:{ Double(index) },set:{ playing=false; index=Int($0.rounded()) }),in:0...Double(trip.samples.count-1),step:1)
                    .accessibilityLabel(diagnosticText("Numer próbki","Sample number"))
                Button {
                    if index == trip.samples.count-1 { index = 0 }
                    playing.toggle()
                } label: { Label(playing ? diagnosticText("Pauza","Pause") : diagnosticText("Odtwórz","Play"),systemImage:playing ? "pause.fill" : "play.fill") }
                Picker(diagnosticText("Tempo","Pace"),selection:$rate) {
                    Text("1×").tag(1)
                    Text("2×").tag(2)
                    Text("4×").tag(4)
                }.pickerStyle(.segmented)
                Text(diagnosticText("1× przesuwa zapis o jedną próbkę na sekundę. Odstępy w zapisie mogą się różnić.","1× plays one sample per second. Recording intervals may vary.")).font(.caption)
            }
            Section {
                LabeledContent("Sadza obliczona",value:reading(point.soot,"g"))
                LabeledContent("Przed filtrem",value:reading(point.temperature,"°C"))
                ForEach([Metric.rpm,.speed,.coolant,.pressure]) { m in
                    HStack { Text(m.info.title); Spacer(); Text(reading(point.additional?[m.rawValue],m.info.unit)) }
                }
            }
        }.navigationTitle(diagnosticText("Odtwarzanie","Playback")).navigationBarTitleDisplayMode(.inline)
        .onChange(of:phase) { _,state in if state != .active { playing = false } }
        .task(id:playing ? rate : 0) {
            guard playing else { return }
            while index+1 < trip.samples.count {
                do { try await Task.sleep(for:.milliseconds(1000/rate)) } catch { return }
                guard playing && !Task.isCancelled else { return }
                index += 1
            }
            playing=false
        }
    }
}

struct CycleAnalysis: View {
    let book: Ledger
    @State private var service = Date().addingTimeInterval(-7*86400)
    private func trend(_ title:String,_ n:Int) -> some View {
        LabeledContent(title,value:(n>0 ? "+" : "") + String(n) + "%")
    }
    private func average(_ events:[Cycle]) -> String {
        let values = events.compactMap { $0.interval }.filter { $0 > 0 }
        guard !values.isEmpty else { return "—" }
        return (values.reduce(0,+)/Double(values.count)).formatted(.number.precision(.fractionLength(0)))+" km · n = "+String(values.count)
    }
    var body: some View {
        List {
            Section(diagnosticText("Ostatnie 3 cykle a poprzednie 3","Last 3 vs previous 3 cycles")) {
                if let change = book.change {
                    trend(diagnosticText("Odstęp między wypalaniami","Interval"),change)
                    if change < 0 { Text(diagnosticText("Ostatnio filtr wypalał się po krótszym dystansie. Porównaj podobne trasy i obciążenie silnika.","Recent intervals have shortened. Compare similar routes and engine loads.")).font(.footnote) }
                }
                if let diff = book.timeChange { trend(diagnosticText("Czas wypalania","Regeneration time"),diff) }
                if let diff = book.residualChange {
                    LabeledContent(diagnosticText("Zmiana sadzy po wypaleniu","Change in residual soot"),value:diff.formatted(.number.precision(.fractionLength(2)))+" g")
                }
                Text(diagnosticText("Każde porównanie wymaga sześciu pełnych aktywnych regeneracji z odpowiednimi pomiarami. Zmiana średniej sama w sobie nie potwierdza usterki.","Each comparison requires six complete active cycles with relevant readings. A change in the mean alone cannot confirm a fault.")).font(.footnote).foregroundStyle(.secondary)
            }
            Section("Prognoza") {
                LabeledContent(diagnosticText("Odstępy w historii","Recorded intervals"),value:String(book.observedKm.count))
                Text(diagnosticText("Prognoza na Monitorze obejmuje zakres z ostatnich 5–10 pełnych cykli po odjęciu bieżącego dystansu. Przy 8 lub więcej pomijamy obie skrajności. Zbyt duży rozrzut lub przekroczenie zakresu ukrywa prognozę.","Monitor uses 5–10 recent intervals minus current distance, omitting both extremes from eight samples. High spread or exceeding the range hides the estimate.")).font(.footnote)
            }
            Section(diagnosticText("Porównaj przed i po serwisie","Compare before and after service")) {
                DatePicker(diagnosticText("Data serwisu","Service date"),selection:$service,in:...Date())
                let older = Array(book.reliableCycles.filter { $0.end < service }.prefix(5))
                let newer = Array(book.reliableCycles.filter { $0.start >= service }.suffix(5))
                LabeledContent(diagnosticText("Przed","Before"),value:average(older))
                LabeledContent(diagnosticText("Po","After"),value:average(newer))
                Text(diagnosticText("Średni odstęp do pięciu najbliższych cykli po każdej stronie daty. Użyto całej dostępnej historii. Data służy wyłącznie temu porównaniu.","Average interval for up to five cycles on each side, using all available history. The date only applies to this comparison.")).font(.footnote)
            }
        }.navigationTitle(diagnosticText("Analiza DPF","DPF analysis"))
    }
}
