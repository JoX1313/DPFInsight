import Foundation

enum Bus: String, CaseIterable {
    case automatic = "Auto", can11 = "11-bit", can29 = "29-bit"
    var setup: [ELMCommand] {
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
        switch self {
        case .a: return [.ashA,.inlet,.outlet,.surface]
        case .b: return [.timeB,.inlet,.outlet,.surface]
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
    var software = ""
    var status = RegenState.unknown
    var trigger: Double?
    var samples = [Metric: Sample]()
    var results = [ELMCommand: String]()
    var running: Bool { phase == .probing || phase == .running }
    var dpfCount: Int {
        let keys: [Metric] = [.calculated, .measured, .distance, .ash, .elapsed,
                              .pressure, .inlet, .outlet, .surface]
        return keys.filter { samples[$0] != nil }.count
    }
    var report: String {
        // Only fixed identifiers and outcome categories. Never include vehicle or network identifiers.
        (["DPF Insight 0.4.2",bus.rawValue,profile.rawValue] +
            results.keys.sorted { $0.rawValue < $1.rawValue }.map { $0.rawValue + " " + (results[$0] ?? "-") })
            .joined(separator: "\n")
    }
    func display(_ metric: Metric) -> String {
        if metric == .ecu && !part.isEmpty { return [part,software].filter { !$0.isEmpty }.joined(separator:" · ") }
        guard let sample = samples[metric] else { return "—" }
        let digits = metric == .pressure ? 1 : metric.digits
        return sample.value.formatted(.number.precision(.fractionLength(digits)))
    }
    mutating func apply(_ cmd: ELMCommand, _ value: DPFResult) {
        samples = samples.filter { $0.value.command != cmd }
        if cmd == .regen { status = .unknown; trigger = nil }
        guard value.valid == 1 else { return }
        let x = value.first
        func put(_ key: Metric, _ number: Double) { samples[key] = Sample(value: number, command: cmd) }
        switch cmd {
        case .calcA,.calcB: put(.calculated,x)
        case .measuredA,.measuredB: put(.measured,x)
        case .distanceA,.distanceB: put(.distance,x)
        case .ashA: put(.ash,x)
        case .timeB: put(.elapsed,x)
        case .speed: put(.speed,x)
        case .rpm: put(.rpm,x)
        case .volts: put(.voltage,x)
        case .oil: put(.oil,x)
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
            if value.mask & 16 != 0 { trigger = value.second }
        default: break
        }
    }
}

extension AdapterLink {
    func stopDiagnostics() {
        diagnosticTask?.cancel()
        diagnosticTask = nil
        live = LiveSession()
    }
    func startDiagnostics(bus: Bus, layout: Layout) {
        guard state == .ready, !live.running else { return }
        stopDiagnostics()
        live.phase = .probing
        diagnosticTask = Task { [weak self] in
            do { try await self?.probe(bus, layout) }
            catch { if !Task.isCancelled { self?.live.phase = .failed } }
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
        if reply == "—" { return "N/A" }
        let bytes = reply.filter { !$0.isWhitespace }
        let prefix = code > 0xFFFF ? "7F22" : "7F01"
        if bytes.count == 6, bytes.hasPrefix(prefix), let nrc = UInt8(bytes.suffix(2), radix: 16) {
            return String(format: "NRC %02X", Int(nrc))
        }
        let length = dpf_data_length(code, reply)
        guard length > 0 else { return "FORMAT" }
        if (code == 0x018B || code == 0x017A) && length == 7 ||
           code == 0x017C && length == 9 { return "NO FIELD" }
        return "FORMAT " + String(length) + " B"
    }
    private func readID(_ cmd: ELMCommand) async throws -> String {
        let reply = try await ask(cmd)
        var chars = [CChar](repeating: 0, count: 32)
        guard let code = UInt32(cmd.rawValue, radix:16) else { return "" }
        let n = dpf_identity(code,reply,&chars,32)
        live.results[cmd] = n > 0 ? "OK" : failureLabel(code, reply)
        return n > 0 ? String(cString: chars) : ""
    }
    private func query(_ cmd: ELMCommand) async throws -> DPFResult {
        let reply = try await ask(cmd)
        guard let number = UInt32(cmd.rawValue, radix: 16) else { throw CancellationError() }
        let reading = dpf_decode(number,reply)
        live.results[cmd] = reading.valid == 1 ? "OK" : failureLabel(number, reply)
        return reading
    }
    private func probe(_ selection: Bus, _ requested: Layout) async throws {
        let buses: [Bus] = selection == .automatic ? (requested.fingerprint.isEmpty ? [.can11,.can29] : [.can11]) : [selection]
        var detected = false
        for bus in buses {
            live = LiveSession(phase: .probing, bus: bus)
            var configured = true
            for command in bus.setup {
                let ok = try await ask(command) == "OK"
                live.results[command] = ok ? "OK" : "ERROR"
                if !ok { configured = false; break }
            }
            if !configured { continue }
            let support = try await query(.supported)
            var part = ""
            if bus == .can11 && requested != .standard { part = try await readID(.part) }
            if support.valid == 1 || !part.isEmpty {
                live.part = part
                if !part.isEmpty {
                    let version = try await readID(.software)
                    live.software = version
                }
                detected = true
                break
            }
        }
        guard detected else { live.phase = .failed; return }
        let fuel = try await query(.fuel)
        // The user explicitly starts a VAG diesel test. Never override a contrary fuel response.
        if fuel.valid == 1 && ![4,19,23].contains(Int(fuel.first)) { live.phase = .failed; return }
        var accepted = [ELMCommand]()
        let standard: [ELMCommand] = [.regen,.delta,.temps,.rpm,.coolant,.oil,.speed,.volts]
        for cmd in standard {
            let response = try await query(cmd)
            if response.valid == 1 { accepted.append(cmd); live.apply(cmd,response) }
        }
        let candidates: [Layout] = requested == .automatic ? [.a,.b] : [requested]
        // Manufacturer-specific definitions are documented only at 7E0/7E8.
        // Missing fuel and part IDs are inconclusive. Require two actual DPF responses.
        if live.bus == .can11 && requested != .standard {
            for candidate in candidates where !candidate.fingerprint.isEmpty {
                var matches = [(ELMCommand,DPFResult)]()
                for cmd in candidate.fingerprint {
                    let result = try await query(cmd)
                    if result.valid == 1 { matches.append((cmd,result)) }
                }
                guard matches.count >= 2 else { continue }
                live.profile = candidate
                for (cmd,result) in matches { accepted.append(cmd); live.apply(cmd,result) }
                for cmd in candidate.extra {
                    if (cmd == .inlet || cmd == .outlet) && accepted.contains(.temps) { continue }
                    let result = try await query(cmd)
                    if result.valid == 1 { accepted.append(cmd); live.apply(cmd,result) }
                }
                break
            }
        }
        guard !accepted.isEmpty else { live.phase = .failed; return }
        live.phase = .running
        let fast: Set<ELMCommand> = [.regen,.delta,.temps,.inlet,.outlet,.rpm,.speed,.calcA,.calcB]
        let hasFast = accepted.contains { fast.contains($0) }
        var cycle = 0
        var misses = 0
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(1))
            cycle = (cycle+1)%4
            var received = false
            for cmd in accepted where cycle == 0 || fast.contains(cmd) || !hasFast {
                let result = try await query(cmd)
                live.apply(cmd,result)
                if result.valid == 1 { received = true }
            }
            misses = received ? 0 : misses + 1
            if misses >= 4 {
                live.samples.removeAll(); live.status = .unknown; live.trigger = nil
                live.phase = .failed
                return
            }
        }
    }
}
