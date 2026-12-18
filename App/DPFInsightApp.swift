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
    case adapter, customize, add, settings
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
                    MonitorView(panel: $panel, selected: $metric, tab:$tab)
                        .tabItem { Label("Monitor", systemImage: "gauge.with.dots.needle.67percent") }.tag(0)
                    DiagnosticsHome(selected:$metric, panel:$panel)
                        .tabItem { Label("Diagnostyka",systemImage:"stethoscope") }.tag(1)
                    HistoryView()
                        .tabItem { Label("Historia", systemImage:"clock.arrow.circlepath") }.tag(2)
                    NavigationStack { GarageView(panel:$panel) }
                        .tabItem { Label("Garaż", systemImage:"car.2.fill") }.tag(3)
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
                    case .settings: SettingsView(panel:$panel)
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
        .onAppear { if !link.live.running { DriveActivity.shared.stop() } }
        .onChange(of: garageID) { _, _ in
            let resume = link.live.running
            link.stopDiagnostics()
            link.journal = Journal()
            if resume { link.startDiagnostics(bus: .automatic, layout: .automatic) }
        }
        .onChange(of: activity, initial: true) { _, phase in
            if phase == .background {
                link.live.abortSurvey = true
                link.live.wantSurvey = false
                link.live.eraseRequest = nil
                if !link.keepBLE { link.suspend() }
            }
            else if phase == .active && introduced && !model.demo { link.resume() }
        }
        .task(id: model.demo && activity == .active) {
            if activity == .active && model.demo { await model.run() }
        }
    }
}

import ActivityKit

@MainActor
final class DriveActivity {
    static let shared = DriveActivity()
    private var current: Activity<DPFAttributes>?
    private var last: Date?
    private var previous = ""
    var available: Bool {
        if #available(iOS 18.0, *) { return ActivityAuthorizationInfo().areActivitiesEnabled }
        return false
    }
    func update(_ live: LiveSession) {
        guard available, UserDefaults.standard.bool(forKey:"driveActivity"), live.phase == .running,
              let stamp = live.updated else { stop(); return }
        guard live.dpfCount > 0 else { stop(); return }
        if let item = current, item.activityState == .dismissed || item.activityState == .ended { return }
        if stamp.timeIntervalSince(last ?? .distantPast) < 12 && previous == live.statusTitle { return }
        func formatted(_ key: Metric, _ unit: String) -> String {
            guard let number = live.number(key) else { return "—" }
            return number.formatted(.number.precision(.fractionLength(key == .calculated ? 1 : 0))) + unit
        }
        let state = DPFAttributes.ContentState(title: NSLocalizedString(live.statusTitle, comment:""),
            soot: formatted(.calculated," g"),heat:formatted(.inlet,"°C"),distance:formatted(.distance," km"),
            burning:live.burning,time:stamp)
        let content = ActivityContent(state:state,staleDate:stamp.addingTimeInterval(35))
        if let item = current { Task { await item.update(content) } }
        else if UIApplication.shared.applicationState == .active {
            do {
                current = try Activity.request(attributes:DPFAttributes(),content:content,pushType:nil)
                UserDefaults.standard.set(false,forKey:"activityFailed")
            } catch { UserDefaults.standard.set(true,forKey:"activityFailed") }
        }
        last = stamp
        previous = live.statusTitle
    }
    func stop() {
        let old = Activity<DPFAttributes>.activities
        current = nil
        last = nil
        for item in old { Task { await item.end(nil,dismissalPolicy:.immediate) } }
    }
}
