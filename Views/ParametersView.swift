import SwiftUI

struct MetricValue: View {
    @EnvironmentObject var model: MonitorModel
    @EnvironmentObject var link: AdapterLink
    let metric: Metric
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(model.demo ? model.value(metric) : link.live.display(metric)).monospacedDigit()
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
    @State private var search = ""
    var matches: [Metric] {
        let items = Metric.allCases.filter { search.isEmpty || String(localized: $0.info.title).localizedCaseInsensitiveContains(search) }
        guard !model.demo, link.live.phase == .running else { return items }
        func available(_ item: Metric) -> Bool {
            link.live.samples[item] != nil || (item == .ecu && !link.live.part.isEmpty)
        }
        return items.filter(available) + items.filter { !available($0) }
    }
    var body: some View {
        NavigationStack {
            List {
                if !model.demo && !link.live.running {
                    Label("Dostępne są opisy parametrów", systemImage: "antenna.radiowaves.left.and.right.slash")
                        .foregroundStyle(.secondary).font(.footnote)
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
            .overlay { if matches.isEmpty { ContentUnavailableView.search(text: search) } }
            .navigationTitle("Parametry")
            .searchable(text: $search, prompt: "Szukaj parametru")
        }
    }
}

struct MetricDetail: View {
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
                        Text("UDS · F187 / F189").font(.caption)
                    } else { Text("Brak danych DPF").font(.caption.bold()) }
                    Spacer()
                    Button("Gotowe") { dismiss() }
                }
                Text(metric.info.title).font(.title2.bold())
                MetricValue(metric: metric).font(.largeTitle.bold())
                Divider()
                Text(metric.info.detail).foregroundStyle(.secondary)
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
