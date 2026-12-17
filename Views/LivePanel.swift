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
                    Label("Brak zgodnych odczytów", systemImage: "exclamationmark.triangle")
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
