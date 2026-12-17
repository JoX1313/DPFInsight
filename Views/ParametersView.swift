import SwiftUI
import SwiftData

struct MetricValue: View {
    @AppStorage("currentVehicle") private var vehicleID = ""
    @Query private var garage: [Vehicle]
    private var content: String {
        if model.demo { return model.value(metric) }
        if metric == .engine, let label = garage.first(where: { $0.id.uuidString == vehicleID })?.engine,
           !label.isEmpty { return label + " · " + NSLocalizedString("Garaż", comment: "") }
        return link.live.display(metric)
    }
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    let metric: Metric
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(content).monospacedDigit()
            if !metric.info.unit.isEmpty {
                Text(verbatim: metric.info.unit == "obr./min" ? "rpm" : (metric.info.unit == "mg/skok" ? String(localized: "mg/skok") : metric.info.unit)).font(.caption).foregroundStyle(.secondary)
            }
        }.minimumScaleFactor(0.7).accessibilityElement(children: .combine)
    }
}

struct ParametersView: View {
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    @Binding var selected: Metric?
    @AppStorage("currentVehicle") private var selectedID = ""
    @Query private var vehicles: [Vehicle]
    @AppStorage("showMissing") private var showMissing = false
    @State private var search = ""
    var matches: [Metric] {
        let items = Metric.allCases.filter { search.isEmpty || String(localized: $0.info.title).localizedCaseInsensitiveContains(search) }
        guard !model.demo, link.live.phase == .running else { return items }
        func available(_ item: Metric) -> Bool {
            link.live.available(item) || (item == .engine && vehicles.contains { $0.id.uuidString == selectedID && !$0.engine.isEmpty })
        }
        return items.filter(available) + ((showMissing || !search.isEmpty) ? items.filter { !available($0) } : [])
    }
    var body: some View {
        NavigationStack {
            List {
                if !model.demo && !link.live.running {
                    Label("Dostępne są opisy parametrów", systemImage: "antenna.radiowaves.left.and.right.slash")
                        .foregroundStyle(.secondary).font(.footnote)
                }
                if !model.demo && link.live.phase == .running {
                    Toggle("Pokaż niedostępne", isOn: $showMissing)
                    if showMissing { Text(diagnosticText("Dotknij parametru bez wartości, aby sprawdzić przyczynę.","Tap any missing value to see why.")).font(.caption).foregroundStyle(.secondary) }
                }
                ForEach(matches) { item in
                    Button { selected = item } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.info.icon).frame(width: 24).foregroundStyle(Color.accentInk)
                            Text(item.info.title).font(.subheadline)
                            Spacer()
                            MetricValue(metric: item).font(.headline)
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                        }.padding(.vertical, 7).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            .overlay { if matches.isEmpty && !search.isEmpty { ContentUnavailableView.search(text: search) } }
            .navigationTitle("Parametry")
            .searchable(text: $search, prompt: "Szukaj parametru")
        }
    }
}

struct MetricDetail: View {
    @AppStorage("currentVehicle") private var key = ""
    @Query private var vehicles: [Vehicle]
    private var garageEngine: String { vehicles.first { $0.id.uuidString == key }?.engine ?? "" }
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    @Environment(\.dismiss) private var dismiss
    let metric: Metric
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Image(systemName: metric.info.icon).font(.title2).foregroundStyle(Color.accentInk)
                    if model.demo {
                        Text("DEMO · Symulacja").font(.caption.bold())
                    } else if let sample = link.live.samples[metric] {
                        Text("ECU · " + sample.command.rawValue + " · " + link.live.profile.rawValue).font(.caption.monospaced())
                    } else if metric == .ecu && !link.live.part.isEmpty {
                        Text(verbatim: link.live.part.hasPrefix("HW ") ? "UDS · F191" : "UDS · F187").font(.caption)
                    } else if metric == .engineType && !link.live.engineName.isEmpty {
                        Text(verbatim: "UDS · F197")
                    } else if metric == .engine && !garageEngine.isEmpty {
                        Text("Garaż")
                    } else if link.live.available(metric) {
                        Text("Szacunek").font(.caption)
                    } else { Text("Brak zgodnych odczytów").font(.caption.bold()) }
                    Spacer()
                    Button("Gotowe") { dismiss() }
                }
                Text(metric.info.title).font(.title2.bold())
                MetricValue(metric: metric).font(.largeTitle.bold())
                Divider()
                Text(metric.info.detail).foregroundStyle(.secondary)
                if !model.demo, let why = link.live.reason(metric) {
                    VStack(alignment:.leading,spacing:8) {
                        Label(diagnosticText("Dlaczego nie ma wartości?","Why is this missing?"),systemImage:"info.circle").font(.headline)
                        Text(why).font(.subheadline).textSelection(.enabled)
                    }.padding().background(.quaternary,in:RoundedRectangle(cornerRadius:16))
                }
                if !model.demo && metric == .oil && link.live.number(.oil) == 0 {
                    Text(diagnosticText("Odczyt wynosi 0°C. Sam wynik nie rozstrzyga, czy to temperatura oleju, czy wartość zastępcza. Porównaj źródła w diagnostyce.","A zero reading alone cannot distinguish actual temperature from a placeholder. Compare sources in diagnostics.")).font(.footnote)
                }

                if !model.demo && link.live.available(metric), let stamp = link.live.updated {
                    Text(stamp, style: .time).font(.caption.monospacedDigit())
                }
                if chartMetrics.contains(metric) {
                    TrendChart(book: model.demo ? Ledger.demo : link.journal.visible, since: Date().addingTimeInterval(-2592000), metric: metric)
                }
                if metric == .load || metric == .duration { Text("guide.estimate").font(.footnote) }
            }.padding(24)
        }
    }
}

struct CustomizeView: View {
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    var body: some View {
        List {
            Section {
                ForEach(Metric.allCases) { item in
                    let chosen = model.cards.contains(item)
                    Button {
                        if chosen { model.cards.removeAll { $0 == item } }
                        else { model.cards.append(item) }
                    } label: {
                        HStack {
                            Text(item.info.title).foregroundStyle(Color.primary)
                            Spacer()
                            Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                        }
                    }
                    .accessibilityValue(chosen ? Text("Wybrano") : Text("Nie wybrano"))
                    .disabled(chosen && model.cards.count == 1)
                }
            } header: {
                Text("Zostaw co najmniej jedną kartę. Kolejność wyboru określa układ.")
            }
        }.navigationTitle("Karty monitora")
    }
}
extension LiveSession {
    func reason(_ metric: Metric) -> String? {
        guard !available(metric) else { return nil }
        if conflict { return diagnosticText("Sprawdź pojazd wybrany w garażu. Zmienił się sterownik.","Check garage selection. ECU changed.") }
        if phase == .idle { return diagnosticText("Połącz adapter i rozpocznij odczyt.","Connect an adapter and start reading.") }
        if metric == .duration { return diagnosticText("Czas pojawi się podczas obserwowanej regeneracji.","Duration appears during an observed regeneration.") }
        if metric == .load { return diagnosticText("Potrzebna masa sadzy oraz próg w garażu lub pięć zgodnych, pełnych cykli aktywnych tego auta.","Requires soot mass and a garage threshold or five consistent complete active cycles.") }
        if metric == .engine { return diagnosticText("Ten profil nie potwierdził kodu silnika. Dane z garażu są oznaczone oddzielnie.","Engine code not verified. Garage data is labelled separately.") }
        if [.post1,.post2,.post3,.highEGR,.lowEGR].contains(metric) {
            return diagnosticText("Aplikacja nie ma zweryfikowanego przelicznika lub przypisania dla tego kanału. Czasy dotrysku i kanały EGR A/B są osobnymi pomiarami.","No verified mapping or conversion. Pulse duration and EGR A/B are separate readings.")
        }
        let keys: [Metric:[ELMCommand]] = [
            .calculated:[.calcA,.calcB],.measured:[.measuredA,.measuredB],.distance:[.distanceA,.distanceB],
            .elapsed:[.timeA,.timeB],.ash:[.ashA,.ashB],.ashLimit:[.ashLimit],.interrupted:[.interrupted],.sinceFuel:[.sinceFuel],
            .oil:Self.oils,.pressure:[.delta],.inlet:[.temps,.inlet],.outlet:[.temps,.outlet],.surface:[.surface],
            .pulse1:[.pulse1],.pulse2:[.pulse2],.pulse3:[.pulse3],.rawDelta:[.rawDelta],.egrA:[.egr],.egrB:[.egr],
            .engineType:[.engineType],.ecu:[.part,.hardware],.speed:[.speed],.voltage:[.volts],.coolant:[.coolant],.rpm:[.rpm]]
        let list = keys[metric] ?? Self.extended.filter { String(describing:$0) == metric.rawValue }
        let details = list.compactMap { cmd -> String? in
            guard let result = results[cmd] else { return nil }
            let message: String
            if result == "NRC 31" { message = diagnosticText("Sterownik odrzucił zapytanie w tej sesji.","ECU rejected this request in this session.") }
            else if result.hasPrefix("NRC") { message = diagnosticText("Sterownik zwrócił odpowiedź odmowną.","Negative ECU response.") }
            else if result == "OUT OF RANGE" { message = diagnosticText("Wynik poza zakresem przelicznika. Sprawdzamy skalę odczytu.","Outside decoder range. Conversion needs verification.") }
            else if result == "NO FIELD" || result == "OK" { message = diagnosticText("Odpowiedź nie zawiera użytecznej wartości tego pola.","Response has no usable value for this field.") }
            else if result.hasPrefix("FORMAT") { message = diagnosticText("Aplikacja nie rozpoznała formatu odpowiedzi.","App could not decode the response format.") }
            else { message = diagnosticText("Brak danych. Możliwy brak obsługi lub przerwa w komunikacji.","No data. Possible unsupported request or communication issue.") }
            return cmd.rawValue + " · " + result + "\n" + message
        }
        if details.isEmpty {
            return phase == .probing || (!extendedDone && running) ? diagnosticText("Test kanałów jeszcze trwa.","Channel test in progress.") : diagnosticText("Aplikacja nie sprawdziła tego kanału w wybranym profilu.","This channel was not queried in the selected profile.")
        }
        return details.joined(separator:"\n\n")
    }
}
