import SwiftUI
import SwiftData

@main
struct DPFInsightApp: App {
    @AppStorage("appearance") private var appearance = 0
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(appearance == 0 ? nil : (appearance == 1 ? .light : .dark))
                .tint(Color.accentInk)
        }
        .modelContainer(for: Vehicle.self)
    }
}

enum Panel: String, Identifiable {
    case adapter, customize, add
    var id: String { rawValue }
}

struct RootView: View {
    @StateObject private var link = AdapterLink()
    @StateObject private var model = MonitorModel()
    @AppStorage("introduced") private var introduced = false
    @AppStorage("currentVehicle") private var garageID = ""
    @Environment(\.scenePhase) private var activity
    @State private var panel: Panel?
    @State private var metric: Metric?
    @State private var tab = 0
    var body: some View {
        Group {
            if introduced {
                TabView(selection: $tab) {
                    MonitorView(panel: $panel, selected: $metric)
                        .tabItem { Label("Monitor", systemImage: "gauge.with.dots.needle.67percent") }.tag(0)
                    ParametersView(selected: $metric)
                        .tabItem { Label("Parametry", systemImage: "slider.horizontal.3") }.tag(1)
                    HistoryView()
                        .tabItem { Label("Historia", systemImage: "clock.arrow.circlepath") }.tag(2)
                    GarageView(panel: $panel)
                        .tabItem { Label("Garaż", systemImage: "car.2.fill") }.tag(3)
                    SettingsView(panel: $panel)
                        .tabItem { Label("Ustawienia", systemImage: "gearshape") }.tag(4)
                }
                .safeAreaInset(edge: .top, spacing: 0) { DemoBanner() }
            } else {
                WelcomeView {
                    introduced = true
                    if !model.demo { panel = .adapter }
                }
            }
        }
        .sheet(item: $panel) { item in
            NavigationStack {
                Group {
                    switch item {
                    case .adapter: AdapterView { tab = 0 }
                    case .customize: CustomizeView()
                    case .add: VehicleForm()
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) {
                    Button("Zamknij") { panel = nil }
                } }
            }
            .environmentObject(model).environmentObject(link)
        }
        .sheet(item: $metric) { item in
            MetricDetail(metric: item)
                .environmentObject(model).environmentObject(link)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .environmentObject(model).environmentObject(link)
        .onChange(of: garageID) { _, _ in
            let resume = link.live.running
            link.stopDiagnostics()
            link.journal = Journal()
            if resume { link.startDiagnostics(bus: .automatic, layout: .automatic) }
        }
        .onChange(of: activity, initial: true) { _, phase in
            if phase == .background { link.suspend() }
            else if phase == .active && introduced && !model.demo { link.resume() }
        }
        .task(id: model.demo && activity == .active) {
            if activity == .active && model.demo { await model.run() }
        }
    }
}
