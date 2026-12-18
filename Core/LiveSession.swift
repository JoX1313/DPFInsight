import Foundation
#if os(iOS)
import UIKit
#endif
struct ModuleRoute {
    let tx: ELMCommand
    let rx: ELMCommand
    let title: String
    init(_ tx: ELMCommand,_ rx: ELMCommand,_ title: String) {
        self.tx = tx; self.rx = rx; self.title = title
    }
    static let all: [ModuleRoute] = [
        ModuleRoute(.tx11,.rx11,"Silnik|Engine"),
        ModuleRoute(.tx757,.rx757,"Tempomat ACC|ACC"),
        ModuleRoute(.tx74F,.rx74F,"Kamera przednia i asystenci|Front assistance camera"),
        ModuleRoute(.tx710,.rx710,"Brama komunikacyjna|Gateway"),
        ModuleRoute(.tx773,.rx773,"Multimedia|Infotainment"),
        ModuleRoute(.tx713,.rx713,"Hamulce ABS i ESP|ABS and ESC"),
        ModuleRoute(.tx7E1,.rx7E1,"Skrzynia biegów|Transmission"),
        ModuleRoute(.tx714,.rx714,"Zestaw wskaźników|Instruments"),
        ModuleRoute(.tx715,.rx715,"Poduszki powietrzne|Airbags"),
        ModuleRoute(.tx70E,.rx70E,"Centralna elektryka|Body electronics"),
        ModuleRoute(.tx712,.rx712,"Wspomaganie kierownicy|Steering assist"),
        ModuleRoute(.tx746,.rx746,"Klimatyzacja|Climate control"),
        ModuleRoute(.tx70A,.rx70A,"Parkowanie|Parking"),
        ModuleRoute(.tx74E,.rx74E,"Asystent zmiany pasa|Lane change"),
        ModuleRoute(.tx769,.rx769,"Kamera cofania|Rear camera"),
        ModuleRoute(.tx754,.rx754,"Poziomowanie świateł|Headlights"),
        ModuleRoute(.tx730,.rx730,"Asystent świateł|High beam assist"),
        ModuleRoute(.tx70F,.rx70F,"Napęd 4×4|All-wheel drive"),
        ModuleRoute(.tx71D,.rx71D,"Napęd 4×4 II|All-wheel drive II"),
        ModuleRoute(.tx772,.rx772,"Amortyzatory|Dampers"),
        ModuleRoute(.tx755,.rx755,"Zawieszenie|Suspension"),
        ModuleRoute(.tx74A,.rx74A,"Drzwi kierowcy|Driver door"),
        ModuleRoute(.tx74B,.rx74B,"Drzwi pasażera|Passenger door"),
        ModuleRoute(.tx752,.rx752,"Hamulec postojowy|Parking brake"),
        ModuleRoute(.tx70B,.rx70B,"Ciśnienie opon|Tire pressure"),
        ModuleRoute(.tx74C,.rx74C,"Fotel kierowcy|Driver seat"),
        ModuleRoute(.tx74D,.rx74D,"Fotel pasażera|Passenger seat"),
        ModuleRoute(.tx70D,.rx70D,"Komfort|Comfort"),
        ModuleRoute(.tx718,.rx718,"Radio|Radio"),
        ModuleRoute(.tx76C,.rx76C,"Nawigacja|Navigation"),
        ModuleRoute(.tx76F,.rx76F,"Wzmacniacz|Sound system"),
        ModuleRoute(.tx747,.rx747,"Przyczepa|Trailer"),
        ModuleRoute(.tx728,.rx728,"Akumulator|Battery"),
        ModuleRoute(.tx70C,.rx70C,"Kolumna kierownicy|Steering column"),
        ModuleRoute(.tx751,.rx751,"Kąt skrętu|Steering angle"),
        ModuleRoute(.tx732,.rx732,"Dostęp bezkluczykowy|Keyless access"),
        ModuleRoute(.tx723,.rx723,"Klapa bagażnika|Tailgate"),
        ModuleRoute(.tx72D,.rx72D,"Dach|Roof"),
        ModuleRoute(.tx76A,.rx76A,"Ogrzewanie postojowe|Auxiliary heater"),
        ModuleRoute(.tx71B,.rx71B,"Wyświetlacz HUD|Head-up display"),
        ModuleRoute(.tx767,.rx767,"Telematyka|Telematics"),
        ModuleRoute(.tx758,.rx758,"Przetwarzanie obrazu|Image processing"),
        ModuleRoute(.tx756,.rx756,"Drugi radar ACC|Secondary ACC"),
        ModuleRoute(.tx753,.rx753,"Wybierak biegów|Gear selector"),
    ]
}
struct ModuleRead: Codable, Identifiable {
    var id: String
    var names: String
    var codes: [String]?
    var note: String
    init(_ route: ModuleRoute, reply: String) {
        id = String(route.tx.rawValue.suffix(3))
        names = route.title
        var bytes = [UInt8](repeating:0,count:64)
        let n = Int(dpf_uds(reply,&bytes,64))
        let flat = reply.filter { !$0.isWhitespace }
        note = flat.contains("NODATA") ? "NO DATA" : (flat.hasPrefix("7F19") && flat.count == 6 ? "NRC " + flat.suffix(2) : "FORMAT")
        guard n >= 3 else { return }
        note = "OK"
        codes = stride(from:3,to:n,by:4).filter { bytes[$0+3] & bytes[2] & 0xAF != 0 }.map { i in
            let key = UInt16(bytes[i]) << 8 | UInt16(bytes[i+1])
            return FaultScan.label(key) + String(format:"-%02X · %02X", Int(bytes[i+2]), Int(bytes[i+3] & bytes[2]))
        }
    }
}
struct VehicleSurvey: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var modules = [ModuleRead]()
    var finished = false
    var responses: Int { modules.filter { $0.codes != nil }.count }
    var faults: Int { modules.reduce(0) { $0 + ($1.codes?.count ?? 0) } }
    var summary: String {
        let header = "UDS 19 02 AF · " + date.ISO8601Format() + (finished ? "" : " · INCOMPLETE")
        var lines = [header]
        for row in modules {
            let result = row.codes.map { $0.isEmpty ? "0" : $0.joined(separator:", ") } ?? row.note
            lines.append([row.id,row.names,result].joined(separator:" "))
        }
        return lines.joined(separator:"\n")
    }
}
struct ScanDelta: Identifiable {
    let id:String
    let name:String
    var added = [String]()
    var missing = [String]()
    var changed = [String]()
    var comparable = false
}
extension VehicleSurvey {
    func differences(from old:VehicleSurvey) -> [ScanDelta] {
        let ids = Set((old.modules+modules).map { $0.id })
        var rows = [ScanDelta]()
        for id in ids.sorted() {
            let first = old.modules.first { $0.id == id }
            let second = modules.first { $0.id == id }
            guard first?.codes != nil || second?.codes != nil else { continue }
            var row = ScanDelta(id:id,name:second?.names ?? first?.names ?? id)
            if let a = first?.codes, let b = second?.codes {
                row.comparable = true
                let prior = Set(a.map { String($0.prefix(8)) })
                let current = Set(b.map { String($0.prefix(8)) })
                row.added = current.subtracting(prior).sorted()
                row.missing = prior.subtracting(current).sorted()
                row.changed = current.intersection(prior).filter { key in
                    Set(a.filter { $0.hasPrefix(key) }) != Set(b.filter { $0.hasPrefix(key) })
                }.sorted()
            }
            rows.append(row)
        }
        return rows
    }
}

struct SignalPoint: Identifiable {
    let id = Date()
    let value: Double
}
enum ClearOutcome: String { case blocked, acknowledged, unconfirmed }


enum Bus: String, CaseIterable {
    case automatic = "Auto", can11 = "11-bit", can29 = "29-bit"
    case broadcast = "CAN 7DF", fast = "KWP FAST", slow = "KWP 5 BAUD", iso = "ISO 9141-2"
    static let selections: [Bus] = [.automatic, .can11, .can29]
    func candidates(_ layout: Layout, retry: Bool) -> [Bus] {
        guard self == .automatic else { return [self] }
        guard layout.fingerprint.isEmpty else { return [.can11] }
        if retry && layout == .automatic { return [.can11, .can29] }
        return [.can11, .broadcast, .can29, .fast, .slow, .iso]
    }
    var setup: [ELMCommand] {
        // Restore adapter defaults before K-line to remove CAN addressing and filters.
        let reset: [ELMCommand] = [.defaults, .echoOff, .linefeedsOff, .headersOff]
        if self == .fast { return reset + [.kwpFast] }
        if self == .slow { return reset + [.kwpSlow] }
        if self == .iso { return reset + [.iso] }
        if self == .broadcast { return [.protocol11, .headersOff, .formatOn, .flowOn, .functional, .rx11] }
        let common: [ELMCommand] = [.headersOff, .formatOn, .flowOn]
        return self == .can29 ? [.protocol29] + common + [.priority, .tx29, .rx29]
                              : [.protocol11] + common + [.tx11, .rx11]
    }
}

// Candidate layouts are identified by responding DIDs, never just a vehicle name.
enum Layout: String, CaseIterable {
    case automatic = "Auto", standard = "OBD-II", a = "VAG 114F", b = "VAG 2609"
    var fingerprint: [ELMCommand] {
        switch self {
        case .a: return [.calcA,.measuredA,.distanceA]
        case .b: return [.calcB,.measuredB,.distanceB]
        default: return []
        }
    }
    var extra: [ELMCommand] {
        let additional: [ELMCommand] = [.oilEngine, .oilAlt, .pulse1, .pulse2, .pulse3, .rawDelta]
        switch self {
        case .a: return [.ashA,.timeA,.inlet,.outlet,.surface,.oilVAG] + additional
        case .b: return [.timeB,.ashB,.inlet,.outlet,.surface,.oilVAG,.ashLimit,.sinceFuel,.interrupted] + additional
        default: return []
        }
    }
}

enum RegenState: String {
    case unknown = "Stan regeneracji nieznany", off = "Brak regeneracji", active = "Regeneracja aktywna"
    case passive = "Regeneracja pasywna", unspecified = "Trwa wypalanie"
}

struct Sample {
    let value: Double
    let command: ELMCommand
}

struct FaultScan: Codable {
    var date = Date()
    var lamp: Bool?
    var count: Int?
    var groups = [String:[String]]()
    var counters: [String:Int]?
    var previousStored: [String]?
    var hasErasable: Bool {
        guard let stored = groups["03"], let pending = groups["07"], count == stored.count else { return false }
        return !stored.isEmpty || !pending.isEmpty
    }
    var added: [String]? {
        guard let old = previousStored, let now = groups["03"] else { return nil }
        return Set(now).subtracting(old).sorted()
    }
    var absent: [String]? {
        guard let old = previousStored, let now = groups["03"] else { return nil }
        return Set(old).subtracting(now).sorted()
    }
    var freeze = [String:String]()
    static let services: [ELMCommand] = [.stored, .pendingCodes, .permanent]
    static func label(_ word: UInt16) -> String {
        ["P","C","B","U"][Int(word >> 14)] + String(format:"%04X", Int(word & 0x3fff))
    }
    mutating func read(_ cmd: ELMCommand, reply: String) -> Bool {
        guard let id = UInt32(cmd.rawValue, radix:16) else { return false }
        var words = [UInt16](repeating:0, count:31)
        let n = dpf_codes(id, reply, &words, 31)
        guard n >= 0 else { return false }
        groups[cmd.rawValue] = words.prefix(Int(n)).map(Self.label)
        return true
    }
    var summary: String {
        var lines = ["MIL " + (lamp.map { $0 ? "ON" : "OFF" } ?? "—") + " · DTC " + (count.map { String($0) } ?? "—")]
        for service in Self.services {
            let code = service.rawValue
            lines.append(code + " " + (groups[code].map { $0.isEmpty ? "0" : $0.joined(separator:", ") } ?? "—"))
        }
        for key in (counters ?? [:]).keys.sorted() { lines.append(key + " " + String(counters?[key] ?? 0)) }
        for key in freeze.keys.sorted() { lines.append("Freeze 0 · " + key + " " + (freeze[key] ?? "")) }
        return lines.joined(separator:"\n")
    }
}

struct Capture {
    var started = Date()
    var first = [ELMCommand:String]()
    var recent = [String]()
    var times = [ELMCommand:Int]()
    var rawValues = [ELMCommand:Double]()
    mutating func add(_ cmd: ELMCommand, _ reply: String, ms: Int) {
        guard cmd != .readUDS && cmd != .eraseEmissions else { return }
        times[cmd] = max(ms, times[cmd] ?? 0)
        // Never capture identity queries, adapter text or commands outside the read list.
        let key = cmd.rawValue
        guard !key.hasPrefix("AT"), !key.hasPrefix("22F"),
              let id = UInt32(key, radix:16), reply.count <= 180,
              reply.allSatisfy({ $0.isHexDigit || $0 == " " || $0 == ":" }) else { return }
        let negative = reply.replacingOccurrences(of:" ",with:"")
        let service = key.prefix(2)
        let nrc = negative.count == 6 && negative.hasPrefix("7F" + service)
        guard nrc || dpf_data_length(id,reply) > 0 else { return }
        let line = String(Int(Date().timeIntervalSince(started)*1000)) + "|" + key + "|" + reply
        if first[cmd] == nil { first[cmd] = line }
        recent.append(line)
        if recent.count > 180 { recent.removeFirst() }
    }
    var text: String {
        let saved = Set(recent)
        let initial = first.values.filter { !saved.contains($0) }.sorted {
            (Int($0.prefix(while: { $0 != "|" })) ?? 0) < (Int($1.prefix(while: { $0 != "|" })) ?? 0)
        }
        return (["DPF-REPLAY-1 ms|request|response"] + initial + recent).joined(separator:"\n")
    }
}

struct LiveSession {
    var survey: VehicleSurvey?
    var wantSurvey = false
    var abortSurvey = false
    var inSurvey = false
    var surveyBlocked = false
    var clearOutcome: ClearOutcome?
    var eraseRequest: Date?
    var erasing = false
    var busyTest: Bool { scanning || rescan || wantSurvey || inSurvey || erasing || eraseRequest != nil }
    var pace: Int { UserDefaults.standard.integer(forKey:"pollMode") }
    var focus: Metric?
    var tracks = [Metric:[SignalPoint]]()
    var capture = Capture()
    var scan: FaultScan?
    var scanning = false
    var rescan = false
    var extendedDone = false
    var conflict = false
    var detailedReport: String {
        report + "\n" + (scan?.summary ?? "") + "\n" + (survey.map { $0.summary + "\n" } ?? "") + capture.text
    }
    static let oils: [ELMCommand] = [.oil,.oilEngine,.oilMeasured,.oilPulse,.oilSimple,.oilAlt,.oilVAG]
    static let extras: [ELMCommand] = [.rawPost1,.rawPost2,.rawPost3,.rawDelta]

    static let extended: [ELMCommand] = [.powerLoad, .mapAir, .airTemp, .airFlow, .runTime, .rail, .tank, .baro, .ambient, .pedal, .rate]
    enum Phase { case idle, probing, running, failed }
    var phase = Phase.idle
    var bus = Bus.automatic
    var profile = Layout.standard
    var part = ""
    var engineName = ""
    var updated: Date?
    var archived = false
    var observableMinutes: Double?
    var estimatedLoad: Double?
    var likely = false
    var statusTitle: String { likely && status == .unknown ? "Prawdopodobna regeneracja" : status.rawValue }
    var burning: Bool { likely || status == .active || status == .passive || status == .unspecified }
    func number(_ key: Metric) -> Double? {
        if key == .duration { return observableMinutes }
        if key == .load { return estimatedLoad }
        return samples[key]?.value
    }
    func available(_ key: Metric) -> Bool {
        number(key) != nil || (key == .ecu && !part.isEmpty) || (key == .engineType && !engineName.isEmpty)
    }
    var software = ""
    var status = RegenState.unknown
    var trigger: Double?
    var meanKm: Int?
    var meanMinutes: Int?
    var supportedFields = [ELMCommand: Int]()
    var samples = [Metric: Sample]()
    var results = [ELMCommand: String]()
    var attemptsByCommand = [ELMCommand: Int]()
    var successes = [ELMCommand: Int]()
    var lastFailure = [ELMCommand: String]()
    var requestedProfile = Layout.automatic
    var retryingProfile = false
    mutating func recordResult(_ cmd: ELMCommand, _ label: String) {
        results[cmd] = label
        attemptsByCommand[cmd, default: 0] += 1
        if label == "OK" { successes[cmd, default: 0] += 1 }
        else { lastFailure[cmd] = label }
    }
    private func reportLine(_ cmd: ELMCommand) -> String {
        var line = cmd.rawValue + " " + (results[cmd] ?? "-")
        if let total = attemptsByCommand[cmd] {
            line += " OK=\(successes[cmd] ?? 0)/\(total)"
            if let error = lastFailure[cmd] { line += " lastError=" + error }
        }
        if let fields = supportedFields[cmd] { line += String(format: " fields=%02X", fields) }
        if let ms = capture.times[cmd] { line += " maxMs=" + String(ms) }
        return line
    }
    var running: Bool { phase == .probing || phase == .running }
    var dpfCount: Int {
        let keys: [Metric] = [.calculated, .measured, .distance, .ash, .elapsed,
                              .pressure, .inlet, .outlet, .surface, .ashLimit, .sinceFuel, .interrupted]
        return keys.filter { samples[$0] != nil }.count
    }
    var previousAttempts = [String]()
    private var attempt: String {
        let lines = results.keys.sorted { $0.rawValue < $1.rawValue }.map { reportLine($0) }
        return ([bus.rawValue, profile.rawValue, "Requested " + requestedProfile.rawValue] + lines).joined(separator: "\n")
    }
    mutating func beginAttempt(_ next: Bus, layout: Layout) {
        var history = previousAttempts
        if !results.isEmpty { history.append(attempt) }
        self = LiveSession(phase: .probing, bus: next)
        requestedProfile = layout
        previousAttempts = history
    }
    var report: String {
        // Only fixed identifiers and outcome categories. Never include vehicle or network identifiers.
        let attempts = previousAttempts + [attempt]
        return "DPF Insight 0.10.0\n" + attempts.joined(separator: "\n---\n")
    }
    func display(_ metric: Metric) -> String {
        if metric == .ecu && !part.isEmpty { return [part,software].filter { !$0.isEmpty }.joined(separator:" · ") }
        if metric == .engineType && !engineName.isEmpty { return engineName }
        guard let value = number(metric) else { return "—" }
        let digits = metric == .pressure ? 1 : metric.digits
        return value.formatted(.number.precision(.fractionLength(digits)))
    }
    mutating func apply(_ cmd: ELMCommand, _ value: DPFResult) {
        samples = samples.filter { $0.value.command != cmd }
        if cmd == .regen { status = .unknown; trigger = nil; meanKm = nil; meanMinutes = nil }
        if cmd == .regen || cmd == .egr {
            supportedFields[cmd] = value.valid == 1 ? Int(value.mask) : nil
        }
        guard value.valid == 1 else { return }
        let x = value.first
        func put(_ key: Metric, _ number: Double) {
            samples[key] = Sample(value: number, command: cmd)
            tracks[key,default:[]].append(SignalPoint(value:number))
            if tracks[key,default:[]].count > 90 { tracks[key]?.removeFirst() }
        }
        switch cmd {
        case .powerLoad: put(.powerLoad,x)
        case .mapAir: put(.mapAir,x)
        case .airTemp: put(.airTemp,x)
        case .airFlow: put(.airFlow,x)
        case .runTime: put(.runTime,x)
        case .rail: put(.rail,x)
        case .tank: put(.tank,x)
        case .baro: put(.baro,x)
        case .ambient: put(.ambient,x)
        case .pedal: put(.pedal,x)
        case .rate: put(.rate,x)
        case .calcA,.calcB: put(.calculated,x)
        case .measuredA,.measuredB: put(.measured,x)
        case .distanceA,.distanceB: put(.distance,x)
        case .ashA,.ashB: put(.ash,x)
        case .ashLimit: put(.ashLimit,x)
        case .sinceFuel: put(.sinceFuel,x)
        case .interrupted: put(.interrupted,x)
        case .timeA,.timeB: put(.elapsed,x)
        case .speed: put(.speed,x)
        case .rpm: put(.rpm,x)
        case .volts: put(.voltage,x)
        case .oil,.oilVAG,.oilEngine,.oilAlt,.oilMeasured,.oilPulse,.oilSimple: put(.oil,x)
        case .egr:
            if value.mask & 2 != 0 { put(.egrA,x) }
            if value.mask & 16 != 0 { put(.egrB,value.second) }
        case .pulse1: put(.pulse1,x)
        case .pulse2: put(.pulse2,x)
        case .pulse3: put(.pulse3,x)
        case .rawDelta: put(.rawDelta,x)
        case .coolant: put(.coolant,x)
        case .delta: put(.pressure,x)
        case .inlet: put(.inlet,x)
        case .outlet: put(.outlet,x)
        case .surface: put(.surface,x)
        case .temps:
            if value.mask & 1 != 0 { put(.inlet,x) }
            if value.mask & 2 != 0 { put(.outlet,value.second) }
        case .regen:
            if value.mask & 1 != 0 {
                if Int(x) & 1 == 0 { status = .off }
                else if value.mask & 2 == 0 { status = .unspecified }
                else { status = Int(x) & 2 == 0 ? .passive : .active }
            }
            if value.mask & 32 != 0 { meanMinutes = Int(value.meanMinutes) }
            if value.mask & 64 != 0 { meanKm = Int(value.meanKm) }
            if value.mask & 16 != 0 { trigger = value.second }
        default: break
        }
    }
}

extension AdapterLink {
    func stopDiagnostics() {
        #if os(iOS)
        DriveActivity.shared.stop()
        #endif
        archiveSession()
        diagnosticTask?.cancel()
        diagnosticTask = nil
        live = LiveSession()
    }
    func startDiagnostics(bus: Bus, layout: Layout) {
        guard state == .ready, !live.running else { return }
        stopDiagnostics()
        journal.begin()
        enableReadings()
        live.phase = .probing
        diagnosticTask = Task { [weak self] in
            do {
                try await self?.probe(bus, layout)
            }
            catch { if !Task.isCancelled { self?.live.phase = .failed } }
            if !Task.isCancelled && self?.live.phase == .failed {
                self?.archiveSession()
            }
        }
    }
    private func ask(_ cmd: ELMCommand) async throws -> String {
        try Task.checkCancellation()
        let start = Date()
        let response: String? = await withCheckedContinuation { cont in
            request(cmd) { cont.resume(returning: $0) }
        }
        try Task.checkCancellation()
        guard let response, state == .ready else { throw CancellationError() }
        live.capture.add(cmd,response,ms: Int(Date().timeIntervalSince(start)*1000))
        return response
    }
    private func failureLabel(_ code: UInt32, _ reply: String) -> String {
        if reply.hasPrefix("—") { return "N/A " + String(reply.dropFirst()) }
        var bytes = reply.filter { !$0.isWhitespace }
        while bytes.count > 6 && code > 0xFFFF && bytes.hasPrefix("7F2278") {
            bytes.removeFirst(6)
        }
        let service = code > 65535 ? code >> 16 : (code > 255 ? code >> 8 : code)
        let prefix = String(format: "7F%02X",service)
        if bytes.count == 6, bytes.hasPrefix(prefix), let nrc = UInt8(bytes.suffix(2), radix: 16) {
            return String(format: "NRC %02X", Int(nrc))
        }
        let length = dpf_data_length(code, reply)
        guard length > 0 else {
            // Only structural categories, never copy raw ECU data into a shared report.
            let kind: String
            if bytes.contains(":") {
                let rows = bytes.split(separator: ":", omittingEmptySubsequences: false)
                let sizes = rows.prefix(10).map { String($0.count) }.joined(separator: "/")
                kind = "MULTILINE segments=" + sizes
            }
            else if !bytes.allSatisfy({ $0.isHexDigit }) { kind = "TEXT" }
            else if bytes.hasPrefix("7F") { kind = "NEGATIVE" }
            else if bytes.hasPrefix(String(format: code > 0xFFFF ? "%06X" : "%04X", code)) { kind = "ECHO" }
            else if bytes.hasPrefix(code > 0xFFFF ? "62" : "41") { kind = "HEADER" }
            else { kind = "OTHER" }
            return "FORMAT " + kind + " n=" + String(bytes.count)
        }
        if [0x22179C,0x221632,0x22179E,0x22202F].contains(code) && length == 2 { return "OUT OF RANGE" }
        if (code == 0x018B || code == 0x0169 || code == 0x017A) && length == 7 ||
           code == 0x017C && length == 9 { return "NO FIELD" }
        return "FORMAT " + String(length) + " B"
    }
    private func readID(_ cmd: ELMCommand) async throws -> String {
        let reply = try await ask(cmd)
        var chars = [CChar](repeating: 0, count: 32)
        guard let code = UInt32(cmd.rawValue, radix:16) else { return "" }
        let n = dpf_identity(code,reply,&chars,32)
        live.recordResult(cmd, n > 0 ? "OK" : failureLabel(code, reply))
        return n > 0 ? String(cString: chars) : ""
    }
    private func query(_ cmd: ELMCommand) async throws -> DPFResult {
        let reply = try await ask(cmd)
        guard let number = UInt32(cmd.rawValue, radix: 16) else { throw CancellationError() }
        let reading = dpf_decode(number,reply)
        if LiveSession.oils.contains(cmd) || LiveSession.extras.contains(cmd) {
            live.capture.rawValues[cmd] = reading.valid == 1 ? reading.first : nil
        }
        live.recordResult(cmd, reading.valid == 1 ? "OK" : failureLabel(number, reply))
        return reading
    }
    // Each pass needs two different matching channels from the same layout.
    // Never reuse a previous connection's samples or infer a layout from the adapter.
    private func detectVAG(_ requested: Layout, hasTemps: Bool) async throws -> [ELMCommand] {
        // A hint only: recheck the full fingerprint even on the same adapter.
        let preferA = UserDefaults.standard.string(forKey: "lastLayout." + journal.vehicle) == Layout.a.rawValue
        let order: [Layout] = preferA ? [.a, .b] : [.b, .a]
        let candidates = requested == .automatic ? order : [requested]
        for candidate in candidates where !candidate.fingerprint.isEmpty {
            var matches = [(ELMCommand, DPFResult)]()
            for cmd in candidate.fingerprint {
                let result = try await readWithRetry(cmd)
                if result.valid == 1 { matches.append((cmd, result)) }
            }
            guard matches.count >= 2 else { continue }
            UserDefaults.standard.set(candidate.rawValue, forKey: "lastLayout." + journal.vehicle)
            live.profile = candidate
            for (cmd, result) in matches { live.apply(cmd, result) }
            // Revisit even the fingerprint channel that missed the first pass.
            var channels = candidate.fingerprint
            for cmd in candidate.extra {
                if [ELMCommand.oilVAG, .oilEngine, .oilAlt].contains(cmd) && live.samples[.oil] != nil { continue }
                if cmd == .rawDelta && live.samples[.pressure] != nil { continue }
                if hasTemps && cmd == .inlet && live.samples[.inlet] != nil { continue }
                if hasTemps && cmd == .outlet && live.samples[.outlet] != nil { continue }
                // Optional channels are retried later, outside the initial probe.
                let result = try await query(cmd)
                if result.valid == 1 {
                    channels.append(cmd)
                    live.apply(cmd, result)
                }
            }
            if live.part.isEmpty {
                let hw = try await readID(.hardware)
                if !hw.isEmpty { live.part = "HW " + hw }
            }
            let name = try await readID(.engineType)
            live.engineName = name
            return channels
        }
        return []
    }

    private func readWithRetry(_ cmd: ELMCommand) async throws -> DPFResult {
        let first = try await query(cmd)
        guard first.valid != 1, cmd.rawValue.hasPrefix("22"),
              let reason = live.results[cmd],
              reason.hasPrefix("FORMAT") || reason.hasPrefix("N/A") || reason == "NRC 78" else { return first }
        try await Task.sleep(for: .milliseconds(450))
        return try await query(cmd)
    }

    // Runs only on the existing serial reader. Always restore physical engine addressing.
    private func surveyModules() async throws {
        live.wantSurvey = false
        guard live.bus == .can11, try await stationary() else { live.surveyBlocked = true; return }
        live.surveyBlocked = false
        live.inSurvey = true
        live.abortSurvey = false
        live.survey = VehicleSurvey()
        defer { if !Task.isCancelled { live.inSurvey = false } }
        for (index, route) in ModuleRoute.all.enumerated() {
            if live.abortSurvey { break }
            if index > 0 && index % 4 == 0 {
                guard try await setEngine(), try await stationary() else { live.surveyBlocked = true; break }
            }
            guard try await ask(route.tx) == "OK", try await ask(route.rx) == "OK" else {
                live.surveyBlocked = true
                break
            }
            if live.abortSurvey { break }
            let reply = try await ask(.readUDS)
            live.survey?.modules.append(ModuleRead(route,reply:reply))
        }
        let restored = try await setEngine()
        let complete = live.survey?.modules.count == ModuleRoute.all.count
        live.survey?.finished = complete && restored
        if let item = live.survey {
            var list = journal.ledger.surveys ?? []
            list.insert(item, at:0)
            journal.ledger.surveys = Array(list.prefix(30))
            let snapshot = live
            journal.save(snapshot,at:Date())
        }
        if !restored { live.phase = .failed; throw CancellationError() }
    }
    private func setEngine() async throws -> Bool {
        guard try await ask(.tx11) == "OK" else { return false }
        return try await ask(.rx11) == "OK"
    }
    private func stationary() async throws -> Bool {
        let speed = try await query(.speed)
        live.apply(.speed,speed)
        return speed.valid == 1 && speed.first == 0
    }
    private func eraseConfirmed(_ requested: Date) async throws {
        live.eraseRequest = nil
        live.erasing = true
        live.clearOutcome = .blocked
        defer { if !Task.isCancelled { live.erasing = false } }
        guard live.bus == .can11, let old = live.scan, old.hasErasable,
              abs(requested.timeIntervalSinceNow) < 10, !journal.writeFailed else { return }
        guard try await setEngine() else { live.phase = .failed; throw CancellationError() }
        try await scanEngine()
        guard let fresh = live.scan, fresh.hasErasable, old.groups == fresh.groups,
              !journal.writeFailed else { return }
        var events = journal.ledger.clearEvents ?? []
        events.insert(fresh,at:0)
        journal.ledger.clearEvents = Array(events.prefix(20))
        let snapshot = live
        journal.save(snapshot,at:Date())
        guard !journal.writeFailed, try await stationary() else { return }
        let rpm = try await query(.rpm)
        live.apply(.rpm,rpm)
        guard rpm.valid == 1, rpm.first == 0, abs(requested.timeIntervalSinceNow) < 15 else { return }
        #if os(iOS)
        guard UIApplication.shared.applicationState == .active else { return }
        #endif
        live.clearOutcome = .unconfirmed
        let result = try await ask(.eraseEmissions)
        if result.filter({ !$0.isWhitespace }) == "44" { live.clearOutcome = .acknowledged }
        live.survey = nil
        try await Task.sleep(for:.milliseconds(800))
        try await scanEngine()
    }
    private func scanEngine() async throws {
        live.scanning = true
        defer { if !Task.isCancelled { live.scanning = false } }
        var scan = FaultScan()
        if let prior = live.scan?.groups["03"] {
            scan.previousStored = prior
        } else if !journal.vehicle.isEmpty {
            scan.previousStored = journal.ledger.reports.compactMap { $0.scan?.groups["03"] }.first
        }
        let lamp = try await query(.mil)
        if lamp.valid == 1 { scan.lamp = lamp.first == 1; scan.count = Int(lamp.second) }
        if [.can11,.can29,.broadcast].contains(live.bus) {
            for cmd in FaultScan.services {
                let reply = try await ask(cmd)
                let ok = scan.read(cmd, reply: reply)
                live.recordResult(cmd, ok ? "OK" : failureLabel(UInt32(cmd.rawValue,radix:16) ?? 0,reply))
            }
            let frame = try await query(.freezeCode)
            if frame.valid == 1 && frame.first > 0 {
                scan.freeze["DTC"] = FaultScan.label(UInt16(frame.first))
                let fields: [(ELMCommand,String,String)] = [(.freezeTemp,"ECT","°C"),(.freezeRPM,"RPM","rpm"),(.freezeSpeed,"VSS","km/h"),(.freezeLoad,"LOAD","%")]
                for (cmd,name,unit) in fields {
                    let v = try await query(cmd)
                    if v.valid == 1 { scan.freeze[name] = String(Int(v.first.rounded())) + " " + unit }
                }
            }
        }
        var counters = [String:Int]()
        for cmd in [ELMCommand.milKm,.milTime,.warmups,.clearKm,.clearTime] {
            let item = try await query(cmd)
            if item.valid == 1 { counters[cmd.rawValue] = Int(item.first) }
        }
        scan.counters = counters
        scan.date = Date()
        live.scan = scan
        live.rescan = false
        let snapshot = live
        journal.save(snapshot, at: Date())
    }
    private func probe(_ selection: Bus, _ requested: Layout, retry: Bool = true) async throws {
        let buses = selection.candidates(requested, retry: retry)
        var detected = false
        for bus in buses {
            live.beginAttempt(bus, layout: requested)
            var configured = true
            for command in bus.setup {
                let answer = try await ask(command)
                let ok = answer == "OK"
                live.results[command] = ok ? "OK" : (answer.hasPrefix("—") ? String(answer.dropFirst()) : "ERROR")
                if !ok { configured = false; break }
            }
            if !configured { continue }
            var support = try await query(.supported)
            if support.valid != 1 && bus == .can11 {
                try await Task.sleep(for: .milliseconds(500))
                support = try await query(.supported)
            }
            var part = ""
            if bus == .can11 && requested != .standard { part = try await readID(.part) }
            // Some ECUs answer live OBD queries despite missing PID support bitmap.
            var basic = false
            if support.valid != 1 && part.isEmpty && (bus == .can11 || bus == .broadcast) {
                let rpm = try await query(.rpm)
                basic = rpm.valid == 1
            }
            if support.valid == 1 || !part.isEmpty || basic {
                live.part = part
                if !part.isEmpty {
                    let version = try await readID(.software)
                    live.software = version
                }
                detected = true
                break
            }
        }
        guard detected else {
            // The adapter may be ready before the ECU on ignition.
            if retry && selection == .automatic && requested == .automatic {
                try await Task.sleep(for: .seconds(3))
                try await probe(selection, requested, retry: false)
            } else {
                live.phase = .failed
            }
            return
        }
        let fuel = try await query(.fuel)
        // Allow engine diagnostics on other fuel types without applying diesel layouts.
        let dieselCandidate = fuel.valid != 1 || [4,19,23].contains(Int(fuel.first))
        var accepted = [ELMCommand]()
        let standard: [ELMCommand] = [.regen,.delta,.temps,.rpm,.coolant,.oil,.speed,.volts,.egr]
        for cmd in standard {
            let response = try await query(cmd)
            if response.valid == 1 { accepted.append(cmd); live.apply(cmd,response) }
        }
        let tryVAG = dieselCandidate && live.bus == .can11 && requested != .standard
        if tryVAG {
            let channels = try await detectVAG(requested, hasTemps: accepted.contains(.temps))
            accepted += channels
        }
        guard !accepted.isEmpty else { live.phase = .failed; return }
        if !journal.accepts(live.part) {
            live.conflict = true
            live.phase = .failed
            live.samples.removeAll()
            return
        }
        live.phase = .running
        observeCycle()

        var extensionQueue = LiveSession.extended
        if live.profile != .standard {
            extensionQueue += (LiveSession.oils + LiveSession.extras).filter { live.results[$0] == nil }
        }
        let fast: Set<ELMCommand> = [.rpm,.speed]
        // Two additional passes interleaved with normal OBD polling, then stop probing.
        var recoveryCycles = tryVAG && live.profile == .standard ? [2, 6] : []
        live.retryingProfile = !recoveryCycles.isEmpty
        var ticks = 0
        var slowIndex = 0
        var lastQuery = [ELMCommand:Date]()
        var checkMissing = [ELMCommand]()
        var checkedExtras = !tryVAG
        var misses = 0
        while !Task.isCancelled {
            try await Task.sleep(for: .milliseconds(live.pace == 1 ? 250 : 5))

            ticks += 1
            if let stamp = live.eraseRequest { try await eraseConfirmed(stamp) }
            if live.rescan {
                if try await stationary() { try await scanEngine() }
                else {
                    live.rescan = false
                    live.wantSurvey = false
                    live.surveyBlocked = true
                }
            }
            if live.wantSurvey { try await surveyModules() }
            // Limit auxiliary queries so DPF polling keeps running during the survey.
            for _ in 0..<min(1, extensionQueue.count) {
                let cmd = extensionQueue.removeFirst()
                let result = try await query(cmd)
                if result.valid == 1 {
                    if LiveSession.oils.contains(cmd) && live.samples[.oil] != nil { continue }
                    if [.rawPost1,.rawPost2,.rawPost3].contains(cmd) { continue }
                    if !accepted.contains(cmd) { accepted.append(cmd) }
                    live.apply(cmd,result)
                }
            }
            if extensionQueue.isEmpty && !live.extendedDone && recoveryCycles.isEmpty && checkedExtras && checkMissing.isEmpty {
                live.extendedDone = true
                let snapshot = live
                journal.save(snapshot, at: Date())
            }
            if recoveryCycles.first == ticks {
                recoveryCycles.removeFirst()
                let channels = try await detectVAG(requested, hasTemps: accepted.contains(.temps))
                if !channels.isEmpty {
                    recoveryCycles.removeAll()
                    extensionQueue += (LiveSession.oils + LiveSession.extras).filter { live.results[$0] == nil }
                    live.extendedDone = false
                    accepted += channels
                }
            }
            live.retryingProfile = !recoveryCycles.isEmpty
            if recoveryCycles.isEmpty && live.profile == .standard { checkedExtras = true }
            if live.profile != .standard && !checkedExtras {
                checkedExtras = true
                checkMissing = live.profile.extra.filter {
                    guard let prior = live.results[$0], !accepted.contains($0) else { return false }
                    return prior != "NRC 31" && prior != "NRC 11"
                }
                for optional in [ELMCommand.temps, .oil, .egr, .regen] where !accepted.contains(optional) {
                    if optional == .temps && (live.samples[.inlet] != nil || live.samples[.outlet] != nil) { continue }
                    if optional == .oil && live.samples[.oil] != nil { continue }
                    checkMissing.insert(optional, at: 0)
                }
                if !accepted.contains(.delta) { checkMissing.append(.delta) }
            }
            // One more check for each missing auxiliary reading, spread over time.
            if ticks.isMultiple(of: 2), !checkMissing.isEmpty {
                let cmd = checkMissing.removeFirst()
                let result = try await query(cmd)
                if result.valid == 1 && !(LiveSession.oils.contains(cmd) && live.samples[.oil] != nil) {
                    accepted.append(cmd)
                    live.apply(cmd, result)
                }
            }
            // One slow job per pass. Check dashboard signals between jobs, avoiding starvation.
            let focus = live.focus.flatMap { live.samples[$0]?.command }
            let slow = accepted.filter { !fast.contains($0) }
            let performance = live.pace == 2 && accepted.contains(.rpm) && accepted.contains(.speed)
            var batch = [ELMCommand]()
            if let focus, accepted.contains(focus) { batch.append(focus) }
            for cmd in [ELMCommand.rpm,.speed] where accepted.contains(cmd) && !batch.contains(cmd) {
                batch.append(cmd)
            }
            if !slow.isEmpty && (!performance || ticks.isMultiple(of:2)) {
                let cmd = slow[slowIndex % slow.count]
                slowIndex += 1
                if !batch.contains(cmd) { batch.append(cmd) }
            }
            if let urgent = accepted.first(where: { key in
                guard [ELMCommand.regen,.temps,.inlet,.outlet,.delta,.calcA,.calcB].contains(key) else { return false }
                let wait = key == .regen ? 1.8 : 3.5
                return Date().timeIntervalSince(lastQuery[key] ?? .distantPast) > wait && !batch.contains(key)
            }) { batch.append(urgent) }
            var received = false
            for cmd in batch {
                if live.wantSurvey || live.rescan || live.eraseRequest != nil { break }
                let result = try await query(cmd)
                lastQuery[cmd] = Date()
                live.apply(cmd,result)
                if result.valid == 1 { received = true }
            }
            if received { observeCycle() }
            misses = received ? 0 : misses + 1
            if misses >= 4 {
                #if os(iOS)
                DriveActivity.shared.stop()
                #endif
                live.samples.removeAll(); live.status = .unknown; live.trigger = nil; live.meanKm = nil; live.meanMinutes = nil
                live.likely = false
                live.observableMinutes = nil
                live.estimatedLoad = nil
                live.phase = .failed
                return
            }
        }
    }
}
