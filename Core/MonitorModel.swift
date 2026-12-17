import Foundation
import Combine

// Synthetic cycle only. No ECU thresholds or diagnostic formulas.
struct DemoFrame {
    let tick: Int
    var burning: Bool { tick >= 60 }
    var load: Double {
        burning ? 100 - Double(tick - 60) * 92 / 30 : 8 + Double(tick) * 92 / 60
    }
    var speed: Double { 78 + sin(Double(tick) / 5) * 12 }
    func reading(_ metric: Metric) -> Reading? {
        let t = Double(tick)
        let heat = burning ? min(1, (t - 60) / 5) : max(0, 1 - t / 8)
        let wave = sin(t / 3)
        switch metric {
        case .powerLoad: return .number(45)
        case .mapAir: return .number(145)
        case .airTemp: return .number(24)
        case .airFlow: return .number(32)
        case .runTime: return .number(850)
        case .rail: return .number(580)
        case .tank: return .number(65)
        case .baro: return .number(100)
        case .ambient: return .number(15)
        case .pedal: return .number(28)
        case .rate: return .number(4)
        case .egrA: return .number(18)
        case .egrB: return .number(40)
        case .pulse1: return .number(burning ? 0.41 : 0)
        case .pulse2: return .number(burning ? 0.23 : 0)
        case .pulse3: return .number(0)
        case .rawDelta: return nil
        case .engineType: return .text("DEMO · TDI")
        case .load: return .number(load)
        case .calculated: return .number(load * 0.235)
        case .measured: return .number(load * 0.21 + wave)
        case .ashLimit: return .number(80)
        case .sinceFuel: return .number(min(t, 60) * 0.3)
        case .interrupted: return .number(2)
        case .ash: return .number(28.4)
        case .distance: return .number(min(t, 60) * 5 + max(0, t - 60) * 0.5)
        case .elapsed: return .number(min(t, 60) * 6 + max(0, t - 60) * 0.5)
        case .duration: return burning ? .number((t - 60) * 0.5) : nil
        case .inlet: return .number(290 + heat * 320 + wave * 12)
        case .outlet: return .number(253 + heat * 313 + wave * 9)
        case .surface: return .number(196 + heat * 271 + wave * 4)
        case .pressure: return .number(11 + load * 0.23 + wave * 2)
        case .lowEGR: return .number(burning ? 100 : 61 + wave * 8)
        case .highEGR: return .number(burning ? 100 : 73 + wave * 6)
        case .post1: return .number(burning ? 3.2 + wave : 0)
        case .post2: return .number(burning ? 1.4 : 0)
        case .post3: return .number(burning ? 0.55 : 0)
        case .oil: return .number(95 + heat * 5 + wave)
        case .coolant: return .number(90 + wave)
        case .voltage: return .number(14.2 + wave * 0.15)
        case .rpm: return .number(speed * 21)
        case .speed: return .number(speed)
        case .engine: return .text("DEMO-TDI")
        case .ecu: return .text("SIM-01 · v1.0")
        }
    }
}

@MainActor
final class MonitorModel: ObservableObject {
    @Published private(set) var demo = false
    @Published private(set) var frame = DemoFrame(tick: 39)
    @Published var paused = false
    @Published var cards: [Metric] {
        didSet { UserDefaults.standard.set(cards.map(\.rawValue), forKey: "cards") }
    }

    init() {
        let stored = UserDefaults.standard.stringArray(forKey: "cards") ?? []
        let metrics = stored.compactMap(Metric.init(rawValue:))
        cards = metrics.isEmpty ? [.inlet, .outlet, .elapsed, .coolant] : metrics
    }

    func setDemo(_ active: Bool) {
        frame = DemoFrame(tick: 39)
        paused = false
        demo = active
    }

    func switchPhase() {
        frame = DemoFrame(tick: frame.burning ? 0 : 60)
        paused = false
    }

    func run() async {
        while demo && !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            if demo && !paused && !Task.isCancelled {
                frame = DemoFrame(tick: (frame.tick + 1) % 90)
            }
        }
    }

    func value(_ metric: Metric) -> String {
        guard demo, let reading = frame.reading(metric) else { return "—" }
        switch reading {
        case .number(let x): return x.formatted(.number.precision(.fractionLength(metric.digits)))
        case .text(let s): return s
        }
    }
}
