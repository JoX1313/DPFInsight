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

                if !model.demo && link.live.available(metric), let stamp = link.live.updated {
                    Text(stamp, style: .time).font(.caption.monospacedDigit())
                }
                if [Metric.calculated,.ash,.inlet,.distance,.duration].contains(metric) {
                    TrendChart(book: model.demo ? Ledger.demo : link.journal.ledger, since: Date().addingTimeInterval(-2592000), metric: metric)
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
