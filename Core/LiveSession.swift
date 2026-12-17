import Foundation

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

struct LiveSession {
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
        return "DPF Insight 0.7.2\n" + attempts.joined(separator: "\n---\n")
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
        func put(_ key: Metric, _ number: Double) { samples[key] = Sample(value: number, command: cmd) }
        switch cmd {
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
        case .oil,.oilVAG,.oilEngine,.oilAlt: put(.oil,x)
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
        archiveSession()
        diagnosticTask?.cancel()
        diagnosticTask = nil
        live = LiveSession()
    }
    func startDiagnostics(bus: Bus, layout: Layout) {
        guard state == .ready, !live.running else { return }
        stopDiagnostics()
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
        let response: String? = await withCheckedContinuation { cont in
            request(cmd) { cont.resume(returning: $0) }
        }
        try Task.checkCancellation()
        guard let response, state == .ready else { throw CancellationError() }
        return response
    }
    private func failureLabel(_ code: UInt32, _ reply: String) -> String {
        if reply.hasPrefix("—") { return "N/A " + String(reply.dropFirst()) }
        var bytes = reply.filter { !$0.isWhitespace }
        while bytes.count > 6 && code > 0xFFFF && bytes.hasPrefix("7F2278") {
            bytes.removeFirst(6)
        }
        let prefix = code > 0xFFFF ? "7F22" : "7F01"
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
        if code == 0x22179C && length == 2 { return "OUT OF RANGE" }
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
        // Stop immediately on a known non-diesel response.
        if fuel.valid == 1 && ![4,19,23].contains(Int(fuel.first)) { live.phase = .failed; return }
        var accepted = [ELMCommand]()
        let standard: [ELMCommand] = [.regen,.delta,.temps,.rpm,.coolant,.oil,.speed,.volts,.egr]
        for cmd in standard {
            let response = try await query(cmd)
            if response.valid == 1 { accepted.append(cmd); live.apply(cmd,response) }
        }
        let tryVAG = live.bus == .can11 && requested != .standard
        if tryVAG {
            let channels = try await detectVAG(requested, hasTemps: accepted.contains(.temps))
            accepted += channels
        }
        guard !accepted.isEmpty else { live.phase = .failed; return }
        live.phase = .running
        observeCycle()
        let fast: Set<ELMCommand> = [.regen,.delta,.temps,.inlet,.outlet,.rpm,.speed,.calcA,.calcB]
        // Two additional passes interleaved with normal OBD polling, then stop probing.
        var recoveryCycles = tryVAG && live.profile == .standard ? [2, 6] : []
        live.retryingProfile = !recoveryCycles.isEmpty
        var ticks = 0
        var slowIndex = 0
        var checkMissing = [ELMCommand]()
        var checkedExtras = false
        var misses = 0
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(1))

            ticks += 1
            if recoveryCycles.first == ticks {
                recoveryCycles.removeFirst()
                let channels = try await detectVAG(requested, hasTemps: accepted.contains(.temps))
                if !channels.isEmpty {
                    recoveryCycles.removeAll()
                    accepted += channels
                }
            }
            live.retryingProfile = !recoveryCycles.isEmpty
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
                if [ELMCommand.oilVAG,.oilEngine,.oilAlt,.oil].contains(cmd) && live.samples[.oil] != nil { continue }
                let result = try await query(cmd)
                if result.valid == 1 {
                    accepted.append(cmd)
                    live.apply(cmd, result)
                }
            }
            // Avoid long pauses in RPM and temperature updates as more channels appear.
            var batch = accepted.filter { fast.contains($0) }
            let slow = accepted.filter { !fast.contains($0) }
            for _ in 0..<min(3, slow.count) {
                batch.append(slow[slowIndex % slow.count])
                slowIndex = (slowIndex + 1) % slow.count
            }
            var received = false
            for cmd in batch {
                let result = try await readWithRetry(cmd)
                live.apply(cmd,result)
                if result.valid == 1 { received = true }
            }
            if received { observeCycle() }
            misses = received ? 0 : misses + 1
            if misses >= 4 {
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
