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
    @Binding var panel: Panel?
    @Binding var selected: Metric?
    @Binding var tab: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var live: LiveSession { link.live }
    private var burning: Bool { model.demo ? model.frame.burning : live.burning }
    private var car: String {
        if model.demo { return "2.0 TDI · DEMO" }
        return vehicles.first { $0.id.uuidString == current }?.displayName ?? String(localized:"Wybierz pojazd w garażu")
    }
    private func number(_ metric: Metric) -> Double? {
        if !model.demo { return live.number(metric) }
        if case .number(let x)? = model.frame.reading(metric) { return x }
        return nil
    }
    private var extras: [Metric] {
        let used: Set<Metric> = [.calculated,.distance,.inlet,.outlet,.ash,.load,.duration]
        return model.cards.filter { !used.contains($0) && (model.demo || live.available($0)) }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    Button { tab = 3 } label: {
                        HStack {
                            Text(car).font(.headline)
                            Image(systemName:"chevron.down").font(.caption)
                            Spacer()
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if model.demo || (link.state == .ready && live.phase == .running) {
                        if !model.demo && live.busyTest {
                            ProgressView(diagnosticText("Diagnostyka trwa · odczyty wstrzymane","Scanning · readings paused"))
                        } else {
                            instrument
                            details
                        }
                        if !model.demo && link.journal.writeFailed { Label("Błąd zapisu",systemImage:"exclamationmark.triangle") }
                    } else if link.state == .ready {
                        LivePanel()
                    } else {
                        FilterDrawing(fill:-1,burning:false,phase:0).padding(.vertical,24)
                        Text(LocalizedStringKey(link.state.rawValue)).font(.title2.bold())
                        Text("Wybierz adapter lub poznaj monitor na przykładowych danych.").foregroundStyle(.secondary)
                        Button("Adapter OBD2") { panel = .adapter }.buttonStyle(PrimaryAction())
                        Button("Uruchom demo") { link.disconnect(); model.setDemo(true) }.frame(maxWidth:.infinity)
                    }
                }.padding(.horizontal,22).padding(.vertical,12)
            }
            .fullScreenCover(isPresented:$road) { RoadView().environmentObject(link).environmentObject(model) }
            .navigationTitle("DPF Insight").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    if !model.demo && link.state == .ready {
                        Button("Adapter OBD2",systemImage:"antenna.radiowaves.left.and.right") { panel = .adapter }
                    }
                }
                ToolbarItem(placement:.topBarTrailing) {
                    Button("Ustawienia",systemImage:"gearshape") { panel = .settings }
                }
            }
        }
    }
    private func readout(_ metric: Metric, _ large: Bool = false) -> some View {
        Button { selected = metric } label: {
            VStack(alignment:.leading,spacing:4) {
                Text(metric.info.title).font(.caption).foregroundStyle(.secondary)
                MetricValue(metric:metric).font(.system(size:large ? 34 : 19,weight:.medium,design:.rounded))
            }.frame(maxWidth:.infinity,minHeight:48,alignment:.leading).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private var instrument: some View {
        let rpm = number(.rpm) ?? 0
        let fill = model.demo ? model.frame.load : (live.estimatedLoad ?? -1)
        let status = model.demo ? (burning ? "Trwa wypalanie" : "Jazda bez wypalania") : live.statusTitle
        return VStack(alignment:.leading,spacing:14) {
            HStack {
                Image(systemName:burning ? "flame.fill" : "waveform.path.ecg").foregroundStyle(Color.amber)
                Text(LocalizedStringKey(status)).font(.headline)
                Spacer()
                if !model.demo, let stamp = live.updated { Text(stamp,style:.time).font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
            }
            TimelineView(.animation(minimumInterval:1/24,paused:reduce || (model.demo && model.paused) || (rpm == 0 && !burning))) { tick in
                FilterDrawing(fill:fill,burning:burning,phase:reduce ? 0 : Int(tick.date.timeIntervalSinceReferenceDate*24)%120,rpm:rpm)
            }.frame(maxWidth:510).frame(maxWidth:.infinity)
            if fill >= 0 {
                LabeledContent("Zapełnienie",value:"≈ " + String(Int(fill)) + "%").font(.caption.monospacedDigit())
            }
            Divider()
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:type.isAccessibilitySize ? 1 : 2),spacing:12) {
                readout(.calculated,true)
                readout(burning ? .duration : .distance,true)
                readout(.inlet)
                readout(.outlet)
            }
        }.padding(18).foregroundStyle(.white).environment(\.colorScheme,.dark)
        .background(Color(red:0.085,green:0.098,blue:0.111),in:RoundedRectangle(cornerRadius:16))
    }
    @ViewBuilder private var details: some View {
        let book = model.demo ? Ledger.demo : link.journal.visible
        if model.demo {
            Button(LocalizedStringKey(burning ? "Zakończ symulację wypalania" : "Symuluj wypalanie")) { model.switchPhase() }
        } else if live.retryingProfile { ProgressView("Test kompatybilności…") }
        else if live.dpfCount == 0 {
            NavigationLink { CompatibilityView() } label: { Label("Brak danych DPF",systemImage:"info.circle") }
        }
        if !model.demo && number(.speed) == 0 && live.status == .unknown && !burning {
            Text(diagnosticText("Postój · nie udało się potwierdzić stanu wypalania.","Stopped · regeneration status unavailable.")).font(.footnote).foregroundStyle(.secondary)
        }
        if burning {
            Text(diagnosticText("Obserwacja regeneracji trwa. Raport znajdziesz w Historii.","Monitoring regeneration. Find the report in History.")).font(.subheadline)
        } else if let outlook = book.forecast(number(.distance)) {
            NavigationLink { CycleAnalysis(book:book) } label: {
                LabeledContent("Prognoza",value:outlook).font(.headline)
            }
        }
        if let mass = number(.ash) {
            Button { selected = .ash } label: {
                VStack(spacing:8) {
                    LabeledContent("Masa popiołu",value:mass.formatted(.number.precision(.fractionLength(1)))+" g")
                    if let limit = number(.ashLimit),limit>0 {
                        ProgressView(value:min(1,max(0,mass/limit))).tint(Color.accentInk)
                        Text(diagnosticText("Limit ECU","ECU limit")+" · "+limit.formatted()+" g").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.buttonStyle(.plain)
        }
        HStack {
            Button("Tryb jazdy",systemImage:"road.lanes") { road=true }
            Spacer()
            Button("Dostosuj",systemImage:"slider.horizontal.3") { panel = .customize }
        }.font(.subheadline.weight(.medium))
        ForEach(extras) { metric in
            Divider()
            Button { selected = metric } label: {
                HStack { Text(metric.info.title); Spacer(); MetricValue(metric:metric).font(.headline) }
            }.buttonStyle(.plain)
        }
        if !model.demo {
            Button("Zatrzymaj odczyt") { link.pauseReadings() }.font(.footnote).foregroundStyle(.secondary)
        }
    }
}
