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
    @Binding var panel: Panel?
    @Binding var selected: Metric?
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
                    if model.demo || link.state == .ready {
                        if model.demo { FilterPanel() } else { LivePanel() }
                        HStack {
                            Text("Odczyty").font(.title3.bold())
                            Spacer()
                            Button("Dostosuj", systemImage: "slider.horizontal.3") { panel = .customize }
                                .font(.subheadline)
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: type.isAccessibilitySize ? 1 : 2), spacing: 10) {
                            ForEach(model.cards) { item in
                                Button { selected = item } label: {
                                    VStack(alignment: .leading, spacing: 12) {
                                        Image(systemName: item.info.icon).foregroundStyle(Color.accentInk)
                                        Text(item.info.title).font(.subheadline).foregroundStyle(.secondary)
                                            .lineLimit(2, reservesSpace: true)
                                        MetricValue(metric: item).font(.title2.bold())
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(14).background(Color(uiColor: .secondarySystemGroupedBackground),
                                                            in: RoundedRectangle(cornerRadius: 18))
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
