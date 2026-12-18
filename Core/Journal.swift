import Foundation
import AVFoundation

struct Cycle: Codable, Identifiable {
    var id = UUID()
    var session: UUID?
    var start: Date
    var end: Date
    var kind: String
    var result = "Niepełne dane"
    var initial: Double?
    var final: Double?
    var interval: Double?
    var peak: Double?
    var interruptions: Double?
    var travelled: Double?
    var observedStart = false
    var estimatedStart: Bool?
    var minutes: Double { max(0,end.timeIntervalSince(start)/60) }
}

struct ReadingPoint: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var session: UUID?
    var additional: [String:Double]?
    var duringRegen: Bool?
    var soot: Double?
    var ash: Double?
    var temperature: Double?
}

struct ReportEntry: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var text: String
    var detail: String?
    var scan: FaultScan?
    var profile: String?
}

struct Trip: Identifiable {
    let id: UUID
    let samples: [ReadingPoint]
    var start: Date { samples.first?.date ?? .distantPast }
}
struct Ledger: Codable {
    var surveys: [VehicleSurvey]?
    var clearEvents: [FaultScan]?
    var knownPart: String?
    func session(_ id: UUID?) -> Ledger {
        var result = self
        result.points = points.filter { $0.session == id }
        result.cycles = cycles.filter { $0.session == id }
        result.referenceGrams = nil
        return result
    }
    var referenceGrams: Double?
    var points = [ReadingPoint]()
    var cycles = [Cycle]()
    var reports = [ReportEntry]()
    var pending: Cycle?
    var complete: [Cycle] { cycles.filter { $0.result == "Zakończona" && $0.observedStart } }
    var threshold: Double? {
        if let n = referenceGrams, n.isFinite && n >= 1 && n <= 1000 { return n }
        let values = complete.filter { $0.kind == RegenState.active.rawValue }.prefix(10)
            .compactMap { $0.initial }.filter { $0 > 0 }.sorted()
        guard values.count >= 5, let low = values.first, let high = values.last,
              high <= low * 1.4 else { return nil }
        return values[values.count/2]
    }
    // Only compare within the latest uninterrupted drive. Skip mixed sessions,
    // regenerations, stale gaps and very short distances.
    var sootRate: Double? {
        guard let end = points.last, let id = end.session, let g = end.soot,
              let km = end.additional?["distance"], km >= 10 else { return nil }
        var previous = end
        var distance = km
        var result: Double?
        for point in points.dropLast().reversed() {
            guard point.session == id, (0...75).contains(previous.date.timeIntervalSince(point.date)),
                  let start = point.soot, let before = point.additional?["distance"],
                  before <= distance, start <= g, previous.soot.map({ $0 >= start - 0.1 }) == true,
                  point.duringRegen == false, previous.duringRegen == false else { break }
            let delta = km - before
            if delta >= 10 { result = (g-start)*100/delta }
            if delta >= 50 { break }
            previous = point
            distance = before
        }
        return result
    }
    var intervals: [Double] {
        cycles.filter {
            $0.result == "Zakończona" && ($0.observedStart || $0.estimatedStart == true) &&
                $0.kind != RegenState.passive.rawValue
        }.compactMap { $0.interval }.filter { $0 > 0 }
    }
    // Trim isolated extremes only with enough observed cycles.
    var reliableCycles: [Cycle] {
        complete.filter { $0.kind == RegenState.active.rawValue && $0.minutes > 0 }
    }
    var observedKm: [Double] {
        reliableCycles.compactMap { $0.interval }.filter { $0.isFinite && $0 > 0 }
    }
    func forecast(_ km: Double?) -> String? {
        let data = observedKm.prefix(10).sorted()
        guard data.count >= 5, let km, km.isFinite, km >= 0 else { return nil }
        let trim = data.count >= 8 ? 1 : 0
        let low = data[trim], high = data[data.count-1-trim]
        guard low > 0, high/low <= 2, km < high, high < 100000 else { return nil }
        let a = Int(floor(max(0,low-km)/5))*5
        let b = Int(ceil((high-km)/5))*5
        return "≈ " + String(a) + (b == a ? "" : "–" + String(b)) + " km"
    }
    static func changeOfThree(_ values:[Double]) -> Int? {
        let six = Array(values.prefix(6))
        guard six.count == 6, six.allSatisfy({ $0.isFinite && $0 >= 0 }) else { return nil }
        let previous = six.suffix(3).reduce(0,+)
        guard previous > 0 else { return nil }
        let percent = (six.prefix(3).reduce(0,+)/previous - 1)*100
        return abs(percent) < 10000 ? Int(percent.rounded()) : nil
    }
    var change: Int? { Self.changeOfThree(observedKm) }
    var timeChange: Int? { Self.changeOfThree(reliableCycles.map { $0.minutes }) }
    var residualChange: Double? {
        let values = reliableCycles.prefix(6).compactMap { $0.final }.filter { $0 >= 0 }
        guard values.count == 6 else { return nil }
        return (values.prefix(3).reduce(0,+) - values.suffix(3).reduce(0,+))/3
    }
    func trips(after date:Date) -> [Trip] {
        let groups = Dictionary(grouping:points.filter { $0.session != nil },by:{ $0.session })
        return groups.compactMap { key, samples -> Trip? in
            guard let key, samples.count > 1, let last = samples.last, last.date >= date else { return nil }
            return Trip(id:key,samples:samples.sorted { $0.date < $1.date })
        }.sorted { $0.start > $1.start }
    }
    static let demo: Ledger = {
        var book = Ledger()
        let now = Date()
        for i in 0..<10 {
            let at = now.addingTimeInterval(-Double(i+1)*172800)
            let km = Double([290,305,330,364,378,331,372,310,343,374][i])
            let id = UUID()
            book.cycles.append(Cycle(session:id,start: at, end: at.addingTimeInterval(840+Double(i)*24),
                kind: RegenState.active.rawValue, result: "Zakończona", initial: 23+Double(i%3),
                final: 4, interval: km, peak: 612, travelled: 14, observedStart: true))
            for j in -8...28 {
                let t = Double(max(0,j))/28
                let speed = 60 + 12*sin(Double(j)/3)
                let sample = ["rpm":speed*23,"speed":speed,"coolant":90,"distance":km]
                let initial = 23 + Double(i%3)
                let heat = j < 0 ? 240.0 : 510+102*sin(t*Double.pi)
                let stamp = at.addingTimeInterval(Double(j)*(840+Double(i)*24)/28)
                book.points.append(ReadingPoint(date:stamp,session:id,additional:sample,duringRegen:j>=0,
                    soot:initial-(initial-4)*t,ash:28.4-Double(i)*0.1,temperature:heat))
            }
        }
        book.points.sort { $0.date < $1.date }
        return book
    }()
}

// One atomic, bounded local archive per garage UUID. No ECU identifiers in reports.
struct Journal {
    var ledger = Ledger()
    var current: Cycle?
    var vehicle = ""
    var writeFailed = false
    private var last: Date?
    private var latestPoint: ReadingPoint?
    private var lastSave: Date?
    private var previousStatus = RegenState.unknown
    private var hotStart: Date?
    private var seenLowerTemperature = false
    private var initialHotSoot: Double?
    private var coolStart: Date?
    private var stoppedAt: Date?
    private var missingAt: Date?
    private var reportID = UUID()
    private var lastSession: UUID?
    var visible: Ledger {
        guard vehicle.isEmpty else { return ledger }
        guard let id = lastSession ?? ledger.reports.first?.id else { return Ledger() }
        return ledger.session(id)
    }
    mutating func accepts(_ part: String) -> Bool {
        if vehicle.isEmpty { return true }
        if let known = ledger.knownPart { return known == part }
        if !part.isEmpty { ledger.knownPart = part }
        return true
    }
    mutating func begin() { lastSession = reportID }
    static func removeArchive(for id: UUID) throws {
        let path = URL.applicationSupportDirectory.appendingPathComponent("DPF-" + id.uuidString + ".json")
        if FileManager.default.fileExists(atPath: path.path) { try FileManager.default.removeItem(at: path) }
    }
    private var url: URL {
        let key = UUID(uuidString: vehicle)?.uuidString ?? "unassigned"
        #if JOURNAL_REPLAY
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("test.json")
        #else
        return URL.applicationSupportDirectory.appendingPathComponent("DPF-" + key + ".json")
        #endif
    }
    init() {
        vehicle = UserDefaults.standard.string(forKey: "currentVehicle") ?? ""
        if FileManager.default.fileExists(atPath: url.path) {
            do {
                ledger = try JSONDecoder().decode(Ledger.self, from: Data(contentsOf: url))
                if let partial = ledger.pending { ledger.cycles.insert(partial, at: 0); ledger.pending = nil }
            } catch { writeFailed = true }
        }
    }
    mutating func save(_ live: LiveSession, at now: Date) {
        if !live.results.isEmpty {
            let item = ReportEntry(id: reportID, date: now, text: live.report,
                detail: live.detailedReport, scan: live.scan, profile: live.profile.rawValue)
            if ledger.reports.first?.id == reportID { ledger.reports[0] = item }
            else { ledger.reports.insert(item, at: 0) }
        }
        ledger.pending = current
        ledger.reports = Array(ledger.reports.prefix(30))
        ledger.cycles = Array(ledger.cycles.prefix(300))
        if ledger.points.count > 6000 { ledger.points.removeFirst(ledger.points.count-6000) }
        guard !writeFailed else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            try JSONEncoder().encode(ledger).write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try JSONEncoder().encode(ledger).write(to: url, options: .atomic)
            #endif
            lastSave = now
        } catch { writeFailed = true }
    }
    mutating func finish(_ live: LiveSession) {
        if let point = latestPoint, ledger.points.last?.id != point.id {
            ledger.points.append(point)
        }
        latestPoint = nil
        if let item = current { ledger.cycles.insert(item, at: 0) }
        current = nil
        save(live, at: Date())
        reportID = UUID()
        stoppedAt = nil
        missingAt = nil
        last = nil
        lastSave = nil
        previousStatus = .unknown
        hotStart = nil
        coolStart = nil
        initialHotSoot = nil
        seenLowerTemperature = false
    }
    mutating func observe(_ live: LiveSession, now: Date) -> String? {
        lastSession = reportID
        let temp = live.number(.inlet)
        let soot = live.number(.calculated)
        let km = live.number(.distance)
        let count = live.number(.interrupted)
        let dt = now.timeIntervalSince(last ?? now)
        let gap = dt > 30 || dt < 0
        if gap { hotStart = nil; coolStart = nil; previousStatus = .unknown }
        if gap { seenLowerTemperature = false; stoppedAt = nil; missingAt = nil }
        if let temp, temp < 400 { seenLowerTemperature = true }
        if let temp, temp >= 500, let soot {
            if hotStart == nil { hotStart = now; initialHotSoot = soot }
        } else { hotStart = nil; initialHotSoot = nil }
        if let temp, temp < 350 { if coolStart == nil { coolStart = now } }
        else { coolStart = nil }
        let falling = now.timeIntervalSince(hotStart ?? now) >= 45 && (initialHotSoot ?? 0)-(soot ?? 0) > 0.6
        let cool = now.timeIntervalSince(coolStart ?? now) > 90
        let reset = (current?.interval ?? 0) > 10 && (km ?? 100) < 3 &&
            (current?.initial ?? 0) - (soot ?? 100) > 1
        let interrupted = (count ?? 0) > (current?.interruptions ?? 255)
        let ecu: Int32 = live.status == .unknown ? -1 : (live.status == .off ? 0 : 1)
        // Give the slower distance and interruption counters time to catch up.
        if current != nil && ecu == 0 { stoppedAt = stoppedAt ?? now }
        if ecu == 1 || current == nil { stoppedAt = nil }
        if ecu < 0 && (soot == nil || temp == nil) { missingAt = missingAt ?? now }
        else { missingAt = nil }
        let missing = now.timeIntervalSince(missingAt ?? now) >= 30
        let waiting = stoppedAt != nil && now.timeIntervalSince(stoppedAt ?? now) < 30
        let action = dpf_transition(waiting ? -1 : ecu, current == nil ? 0 : 1, falling ? 1 : 0,
            reset ? 1 : 0, interrupted ? 1 : 0, (cool && !waiting) ? 1 : 0, (gap || missing) ? 1 : 0)
        var message: String?
        let kind = ecu == 1 ? live.status.rawValue : "Prawdopodobna regeneracja"
        if current == nil && (action == 1 || action == 2) {
            current = Cycle(session: reportID, start: now, end: now, kind: kind, initial: soot, interval: km,
                interruptions: count, observedStart: previousStatus == .off && ecu == 1)
            if action == 2, seenLowerTemperature, let start = hotStart {
                current?.start = start
                current?.initial = initialHotSoot
                current?.estimatedStart = true
            }
            message = kind
        }
        if var event = current {
            if !gap && !missing && stoppedAt == nil {
                if ecu == 1 && live.status != .unspecified { event.kind = kind }
                event.end = now
                if let soot { event.final = soot }
                if let temp { event.peak = max(event.peak ?? temp, temp) }
                if let speed = live.number(.speed), dt > 0 && event.start < now {
                    event.travelled = (event.travelled ?? 0) + speed*dt/3600
                }
            }
            current = event
            if action >= 3 {
                if action == 3 {
                    event.result = "Zakończona"
                    event.final = soot
                    message = "Regeneracja zakończona"
                }
                if action == 4 { event.result = "Prawdopodobnie przerwana" }
                ledger.cycles.insert(event, at: 0)
                current = nil
                seenLowerTemperature = false
                hotStart = nil
            }
        }
        if soot != nil || temp != nil || live.number(.ash) != nil || live.number(.rpm) != nil {
            let first = latestPoint == nil
            let other = Dictionary(uniqueKeysWithValues: live.samples.map { ($0.key.rawValue, $0.value.value) })
            let point = ReadingPoint(date: now, session: reportID, additional: other, duringRegen: current != nil ? true : (live.status == .unknown ? nil : live.status != .off), soot: soot, ash: live.number(.ash), temperature: temp)
            latestPoint = point
            let interval = now.timeIntervalSince(ledger.points.last?.date ?? .distantPast)
            if first || gap || interval >= 30 || message != nil {
                ledger.points.append(point)
            }
        }
        last = now
        previousStatus = live.status
        if now.timeIntervalSince(lastSave ?? .distantPast) >= 45 || message != nil || action >= 3 {
            save(live, at: now)
        }
        return message
    }
    mutating func calibrate(_ mass: Double?, live: LiveSession) {
        ledger.referenceGrams = mass
        save(live, at: Date())
    }
    mutating func clear() {
        try? FileManager.default.removeItem(at: url)
        self = Journal()
    }
}

@MainActor
private let speaker = AVSpeechSynthesizer()

extension AdapterLink {
    func announce(_ key: String) {
        guard UserDefaults.standard.bool(forKey: "speech") else { return }
        let utterance = AVSpeechUtterance(string: NSLocalizedString(key, comment: ""))
        utterance.voice = AVSpeechSynthesisVoice(language: Bundle.main.preferredLocalizations.first ?? "pl")
        speaker.speak(utterance)
    }
    func archiveSession() {
        guard !live.conflict, !live.archived, !live.results.isEmpty || journal.current != nil else { return }
        let snapshot = live
        journal.finish(snapshot)
        live.archived = true
    }
    func observeCycle() {
        let now = Date()
        let snapshot = live
        if let message = journal.observe(snapshot, now: now) { announce(message) }
        live.updated = now
        live.likely = journal.current != nil && live.status == .unknown
        live.observableMinutes = live.burning ? journal.current?.minutes : nil
        if let mass = live.number(.calculated), !journal.vehicle.isEmpty, let threshold = journal.ledger.threshold, mass >= 0 {
            live.estimatedLoad = mass * 100 / threshold
        } else { live.estimatedLoad = nil }
        #if os(iOS)
        if UserDefaults.standard.bool(forKey:"driveActivity") { DriveActivity.shared.update(live) }
        #endif
    }
}
