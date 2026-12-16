import SwiftUI
import SwiftData

extension Color {
    static let amber = Color(red: 1, green: 0.71, blue: 0.18)
    static let accentInk = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 1, green: 0.71, blue: 0.18, alpha: 1)
        : UIColor(red: 0.59, green: 0.31, blue: 0, alpha: 1)
    })
}

struct PrimaryAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth: .infinity)
            .padding(.vertical, 15).foregroundStyle(.black)
            .background(Color.amber, in: RoundedRectangle(cornerRadius: 15))
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct DemoBanner: View {
    @EnvironmentObject var model: MonitorModel
    var body: some View {
        if model.demo {
            HStack {
                Label("DEMO · Symulacja", systemImage: "waveform.path.ecg")
                Spacer()
                Button(model.paused ? LocalizedStringKey("Wznów") : "Pauza") { model.paused.toggle() }
                    .underline()
                Button("Wyjdź") { model.setDemo(false) }.underline()
            }
            .font(.caption.bold()).foregroundStyle(.black).padding(.horizontal)
            .frame(minHeight: 40).background(Color.amber)
        }
    }
}

struct MonitorView: View {
    @EnvironmentObject var model: MonitorModel
    @Environment(\.dynamicTypeSize) private var type
    @EnvironmentObject var link: AdapterLink
    @Query private var vehicles: [Vehicle]
    @AppStorage("currentVehicle") private var current = ""
    @State private var road = false
    @State private var guide = false
    @Binding var panel: Panel?
    @Binding var selected: Metric?
    private var visibleCards: [Metric] {
        if model.demo || link.live.phase != .running { return model.cards }
        let visible = model.cards.filter { link.live.available($0) }
        return visible.isEmpty ? Array(Metric.allCases.filter { link.live.available($0) }.prefix(4)) : visible
    }
    private var car: String {
        if model.demo { return "Volkswagen · 2.0 TDI" }
        if let v = vehicles.first(where: { $0.id.uuidString == current }) { return v.brand + " " + v.name }
        return String(localized: "Wybierz pojazd w garażu")
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Button { panel = .adapter } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "car.fill").foregroundStyle(Color.accentInk)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(car).font(.headline)
                                Text(model.demo ? "vLinker MC+ · Demo" : (link.active?.name ?? NSLocalizedString(link.state.rawValue, comment: "")))
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.bold())
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if !model.demo && current.isEmpty {
                        Button("Dodaj pojazd", systemImage: "plus.circle") { panel = .add }
                    }
                    if model.demo || link.state == .ready {
                        if model.demo { FilterPanel() }
                        else if link.live.running {
                            LiveHero()
                            if link.live.phase == .running && link.live.dpfCount == 0 && !link.live.retryingProfile {
                                Label("Brak danych DPF", systemImage: "exclamationmark.triangle")
                                Button("Sprawdź kompatybilność") {
                                    link.stopDiagnostics()
                                    link.startDiagnostics(bus: .automatic, layout: .automatic)
                                }
                            }
                        } else { LivePanel() }
                        HStack {
                            Button("Tryb jazdy", systemImage: "road.lanes") { road = true }
                            Spacer()
                            Button("Jak działa DPF?", systemImage: "questionmark.circle") { guide = true }
                        }.font(.subheadline.weight(.medium))
                        if link.journal.writeFailed && !model.demo {
                            Label("Błąd zapisu", systemImage: "exclamationmark.triangle")
                        }
                        HStack {
                            Text("Odczyty").font(.title3.bold())
                            Spacer()
                            Button("Dostosuj", systemImage: "slider.horizontal.3") { panel = .customize }
                                .font(.subheadline)
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: type.isAccessibilitySize ? 1 : 2), spacing: 10) {
                            ForEach(visibleCards) { item in
                                Button { selected = item } label: {
                                    VStack(alignment: .leading, spacing: 12) {
                                        Image(systemName: item.info.icon).foregroundStyle(Color.accentInk)
                                        Text(item.info.title).font(.subheadline).foregroundStyle(.secondary)
                                            .lineLimit(2, reservesSpace: true)
                                        MetricValue(metric: item).font(.title2.bold())
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(14).background(Color(uiColor: .secondarySystemGroupedBackground),
                                                            in: RoundedRectangle(cornerRadius: 13))
                                }.buttonStyle(.plain)
                            }
                        }
                    } else {
                        FilterDrawing(fill: 0, burning: false, phase: 0).padding(20)
                            .background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 22))
                        Text(LocalizedStringKey(link.state.rawValue)).font(.title2.bold())
                        Text("Wybierz adapter lub poznaj monitor na przykładowych danych.")
                            .foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button("Adapter OBD2") { panel = .adapter }.buttonStyle(PrimaryAction())
                        Button("Uruchom demo") { link.disconnect(); model.setDemo(true) }.padding()
                    }
                }.padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .fullScreenCover(isPresented: $road) { RoadView().environmentObject(link).environmentObject(model) }
            .navigationDestination(isPresented: $guide) { GuideView() }
            .toolbar {
                if !model.demo && link.state == .ready {
                    NavigationLink { ScrollView { LivePanel().padding() } } label: {
                        Label("Diagnostyka", systemImage: "waveform.path.ecg")
                    }
                }
            }
            .navigationTitle("DPF Insight").navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct FilterPanel: View {
    @EnvironmentObject var model: MonitorModel
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let frame = model.frame
        let color: Color = frame.burning ? Color(red: 1, green: 0.49, blue: 0.22) : .amber
        VStack(spacing: 12) {
            Label(frame.burning ? LocalizedStringKey("Trwa wypalanie") : "Jazda bez wypalania",
                  systemImage: frame.burning ? "flame.fill" : "road.lanes")
                .font(.subheadline.bold()).foregroundStyle(color)
            FilterDrawing(fill: frame.load, burning: frame.burning, phase: frame.tick)
                .frame(maxWidth: 400)
            HStack(alignment: .firstTextBaseline) {
                Text("Zapełnienie sadzą").font(.subheadline)
                Spacer()
                Text(frame.load / 100, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold)).monospacedDigit()
                    .contentTransition(.numericText())
            }
            ProgressView(value: frame.load, total: 100).tint(color)
            HStack {
                MetricValue(metric: .distance)
                Text("od regeneracji").foregroundStyle(.secondary)
                Spacer()
                if frame.burning { MetricValue(metric: .duration) }
            }.font(.footnote)
            Button { model.switchPhase() } label: {
                Label(frame.burning ? LocalizedStringKey("Zakończ symulację wypalania") : "Symuluj wypalanie",
                      systemImage: frame.burning ? "stop.fill" : "play.fill")
                    .font(.subheadline.bold()).frame(maxWidth: .infinity).padding(.vertical, 11)
                    .background(.white.opacity(0.09), in: Capsule())
            }.buttonStyle(.plain)
        }
        .padding(18).foregroundStyle(.white).environment(\.colorScheme, .dark)
        .background(Color(red: 0.105, green: 0.115, blue: 0.135), in: RoundedRectangle(cornerRadius: 24))
        .animation(reduce ? nil : .easeInOut(duration: 0.28), value: frame.tick)
    }
}

struct LiveHero: View {
    @EnvironmentObject var link: AdapterLink
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var live: LiveSession { link.live }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(LocalizedStringKey(live.statusTitle), systemImage: live.burning ? "flame.fill" : "waveform.path.ecg")
                    .font(.headline).foregroundStyle(live.burning ? Color.amber : .white)
                Spacer()
                if let stamp = live.updated { Text(stamp, style: .time).font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
            }
            if live.phase == .probing || live.retryingProfile {
                ProgressView("Test kompatybilności…").font(.footnote).tint(Color.amber)
            }
            TimelineView(.animation(minimumInterval: 0.125, paused: reduce || live.phase != .running)) { context in
                FilterDrawing(fill: min(100, live.estimatedLoad ?? 0), burning: live.burning,
                              phase: Int(context.date.timeIntervalSinceReferenceDate * 8) % 120)
                    .frame(maxWidth: 410)
            }.frame(maxWidth: .infinity)
            HStack(alignment: .firstTextBaseline) {
                MetricValue(metric: .calculated).font(.system(size: 36, weight: .semibold, design: .rounded))
                Spacer()
                MetricValue(metric: .distance).font(.title2.weight(.medium))
            }.contentTransition(.numericText())
            HStack {
                Text("Sadza obliczona")
                Spacer()
                Text("Od regeneracji")
            }.font(.caption).foregroundStyle(.secondary)
            if let mass = live.number(.ash), let limit = live.number(.ashLimit), limit > 0 {
                Divider()
                LabeledContent("Masa popiołu", value: String(format: "%.1f / %.1f g   ·   %.0f%%", locale: Locale.current, mass, limit, mass*100/limit))
                    .font(.subheadline.monospacedDigit())
                ProgressView(value: min(1,mass/limit)).tint(Color.amber)
            }
            if let load = live.estimatedLoad {
                LabeledContent("Zapełnienie", value: "≈ " + String(Int(load)) + "%")
            }
            if live.burning { LabeledContent("Czas obserwacji", value: live.display(.duration) + " min") }
            else {
                LabeledContent("Prognoza", value: link.journal.ledger.forecast(live.number(.distance)) ?? NSLocalizedString("Za mało danych", comment: ""))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(18).foregroundStyle(.white).environment(\.colorScheme, .dark)
        .background(Color(red: 0.087, green: 0.099, blue: 0.113), in: RoundedRectangle(cornerRadius: 18))
    }
}
