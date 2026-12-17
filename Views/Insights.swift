import SwiftUI
import Charts

struct HistoryView: View {
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    @State private var days = 30
    @State private var metric = Metric.calculated
    @State private var confirm = false
    private var book: Ledger { model.demo ? Ledger.demo : link.journal.ledger }
    var body: some View {
        let data = book
        let date = Date().addingTimeInterval(-Double(days)*86400)
        let items = data.cycles.filter { $0.start >= date }
        NavigationStack {
            List {
                if model.demo { Text("Stałe dane demonstracyjne. Symulacja nie zapisuje historii.") }
                if !model.demo && link.journal.vehicle.isEmpty {
                    Label("Wybierz pojazd w garażu", systemImage: "car")
                }
                if link.journal.writeFailed { Label("Błąd zapisu", systemImage: "exclamationmark.triangle") }
                Picker("Historia", selection: $days) {
                    Text("7 d").tag(7)
                    Text("30 d").tag(30)
                    Text("365 d").tag(365)
                }.pickerStyle(.segmented)
                if !model.demo, let now = link.journal.current {
                    NavigationLink { CycleView(event: now, running: true) } label: {
                        Label("Trwa wypalanie", systemImage: "flame.fill")
                    }
                }
                Section("Historia") {
                    LabeledContent("Zakończona", value: String(items.filter { $0.result == "Zakończona" }.count))
                    LabeledContent("Prawdopodobnie przerwana", value: String(items.filter { $0.result == "Prawdopodobnie przerwana" }.count))
                    LabeledContent("Niepełne dane", value: String(items.filter { $0.result == "Niepełne dane" }.count))
                    if let change = data.change {
                        LabeledContent("Dystans · 3 vs 3", value: (change > 0 ? "+" : "") + String(change) + "%")
                    }
                }
                Section {
                    Picker("Parametry", selection: $metric) {
                        ForEach([Metric.calculated,.ash,.inlet,.distance,.duration]) { m in
                            Text(m.info.title).tag(m)
                        }
                    }
                    TrendChart(book: data, since: date, metric: metric)
                }
                Section("Regeneracje") {
                    if items.isEmpty { Text("Brak wpisów").foregroundStyle(.secondary) }
                    ForEach(items) { event in
                        NavigationLink { CycleView(event: event) } label: {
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
                        Button("Wyczyść", role: .destructive) { confirm = true }
                            .disabled(link.live.running)
                    }
                }
            }
            .confirmationDialog("Wyczyścić historię i raporty?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Usuń", role: .destructive) { link.journal.clear() }
            }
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
            let value = metric == .calculated ? p.soot : (metric == .ash ? p.ash : p.temperature)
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
                            ShareLink(item: report.text) { Label("Udostępnij test bez danych pojazdu", systemImage: "square.and.arrow.up") }
                            Text(verbatim: report.text).font(.caption.monospaced()).textSelection(.enabled)
                        }.padding()
                    }.navigationTitle("Raporty")
                } label: {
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
    @EnvironmentObject var link: AdapterLink
    @EnvironmentObject var model: MonitorModel
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    if model.demo { Text("DEMO · Symulacja").foregroundStyle(Color.amber) }
                    if !model.demo && link.state != .ready {
                        Text(LocalizedStringKey(link.state.rawValue))
                    } else {
                        Text(LocalizedStringKey(model.demo ? (model.frame.burning ? "Trwa wypalanie" : "Jazda bez wypalania") : link.live.statusTitle))
                            .font(.title.bold()).foregroundStyle(Color.amber)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 22) {
                            ForEach([Metric.calculated,.inlet,.distance, (model.demo || link.live.burning) ? .duration : (link.live.available(.outlet) ? .outlet : .rpm)]) { metric in
                                VStack(spacing: 6) {
                                    MetricValue(metric: metric).font(.system(size: 38, weight: .semibold, design: .rounded))
                                    Text(metric.info.title).font(.subheadline).foregroundStyle(.secondary)
                                }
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
