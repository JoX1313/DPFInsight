import Foundation
import Combine
#if os(iOS)
import UIKit
#endif

// Fixed diagnostic commands. Service 04 is gated by a separate confirmation and live checks.
// No arbitrary user input or ECU commands can be enqueued.
enum ELMCommand: String {
    case readUDS = "1902AF", eraseEmissions = "04"
    case tx757 = "ATSH757", rx757 = "ATCRA7C1"
    case tx74F = "ATSH74F", rx74F = "ATCRA7B9"
    case tx710 = "ATSH710", rx710 = "ATCRA77A"
    case tx773 = "ATSH773", rx773 = "ATCRA7DD"
    case tx713 = "ATSH713", rx713 = "ATCRA77D"
    case tx7E1 = "ATSH7E1", rx7E1 = "ATCRA7E9"
    case tx714 = "ATSH714", rx714 = "ATCRA77E"
    case tx715 = "ATSH715", rx715 = "ATCRA77F"
    case tx70E = "ATSH70E", rx70E = "ATCRA778"
    case tx712 = "ATSH712", rx712 = "ATCRA77C"
    case tx746 = "ATSH746", rx746 = "ATCRA7B0"
    case tx70A = "ATSH70A", rx70A = "ATCRA774"
    case tx74E = "ATSH74E", rx74E = "ATCRA7B8"
    case tx769 = "ATSH769", rx769 = "ATCRA7D3"
    case tx754 = "ATSH754", rx754 = "ATCRA7BE"
    case tx730 = "ATSH730", rx730 = "ATCRA79A"
    case tx70F = "ATSH70F", rx70F = "ATCRA779"
    case tx71D = "ATSH71D", rx71D = "ATCRA787"
    case tx772 = "ATSH772", rx772 = "ATCRA7DC"
    case tx755 = "ATSH755", rx755 = "ATCRA7BF"
    case tx74A = "ATSH74A", rx74A = "ATCRA7B4"
    case tx74B = "ATSH74B", rx74B = "ATCRA7B5"
    case tx752 = "ATSH752", rx752 = "ATCRA7BC"
    case tx70B = "ATSH70B", rx70B = "ATCRA775"
    case tx74C = "ATSH74C", rx74C = "ATCRA7B6"
    case tx74D = "ATSH74D", rx74D = "ATCRA7B7"
    case tx70D = "ATSH70D", rx70D = "ATCRA777"
    case tx718 = "ATSH718", rx718 = "ATCRA782"
    case tx76C = "ATSH76C", rx76C = "ATCRA7D6"
    case tx76F = "ATSH76F", rx76F = "ATCRA7D9"
    case tx747 = "ATSH747", rx747 = "ATCRA7B1"
    case tx728 = "ATSH728", rx728 = "ATCRA792"
    case tx70C = "ATSH70C", rx70C = "ATCRA776"
    case tx751 = "ATSH751", rx751 = "ATCRA7BB"
    case tx732 = "ATSH732", rx732 = "ATCRA79C"
    case tx723 = "ATSH723", rx723 = "ATCRA78D"
    case tx72D = "ATSH72D", rx72D = "ATCRA797"
    case tx76A = "ATSH76A", rx76A = "ATCRA7D4"
    case tx71B = "ATSH71B", rx71B = "ATCRA785"
    case tx767 = "ATSH767", rx767 = "ATCRA7D1"
    case tx758 = "ATSH758", rx758 = "ATCRA7C2"
    case tx756 = "ATSH756", rx756 = "ATCRA7C0"
    case tx753 = "ATSH753", rx753 = "ATCRA7BD"
    case defaults = "ATD", functional = "ATSH7DF"
    case iso = "ATTP3", kwpSlow = "ATTP4", kwpFast = "ATTP5"
    case protocol11 = "ATTP6", protocol29 = "ATTP7"
    case headersOff = "ATH0", formatOn = "ATCAF1", flowOn = "ATCFC1"
    case tx11 = "ATSH7E0", rx11 = "ATCRA7E8"
    case priority = "ATCP18", tx29 = "ATSHDA10F1", rx29 = "ATCRA18DAF110"
    case milKm = "0121", clearKm = "0131", warmups = "0130", milTime = "014D", clearTime = "014E"
    case mil = "0101", stored = "03", pendingCodes = "07", permanent = "0A"
    case freezeCode = "020200", freezeLoad = "020400", freezeTemp = "020500", freezeRPM = "020C00", freezeSpeed = "020D00"
    case oilMeasured = "221632", oilPulse = "22179E", oilSimple = "221102"
    case rawPost1 = "22081A", rawPost2 = "22080C", rawPost3 = "22081B"
    case powerLoad = "0104"
    case mapAir = "010B"
    case airTemp = "010F"
    case airFlow = "0110"
    case runTime = "011F"
    case rail = "0123"
    case tank = "012F"
    case baro = "0133"
    case ambient = "0146"
    case pedal = "0149"
    case rate = "015E"
    case supported = "0100", fuel = "0151", speed = "010D", rpm = "010C"
    case oil = "015C", coolant = "0105", volts = "0142"
    case regen = "018B", delta = "017A", temps = "017C"
    case part = "22F187", software = "22F189"
    case calcA = "22114F", measuredA = "22114E", distanceA = "221156"
    case calcB = "222609", measuredB = "221ABE", distanceB = "221ABA"
    case inlet = "2211B2", outlet = "2210F9", surface = "221044"
    case ashB = "221ABD", ashLimit = "221ABF", sinceFuel = "221AC1", interrupted = "221AC9"
    case oilVAG = "22179C", timeA = "22115E"
    case ashA = "22178C", timeB = "221AC3"
    case egr = "0169", oilEngine = "22202F", oilAlt = "2220A1"
    case hardware = "22F191", engineType = "22F197"
    case pulse1 = "22205D", pulse2 = "22205F", pulse3 = "2220C0", rawDelta = "2214F5"
    case identify = "ATI", echoOff = "ATE0", linefeedsOff = "ATL0", voltage = "ATRV"
}

@MainActor protocol Channel: AnyObject {
    var event: ((LinkEvent) -> Void)? { get set }
    func start(_ endpoint: Endpoint?)
    func write(_ data: Data)
    func close()
}

enum LinkEvent {
    case bleTrace(String)
    case found(Adapter), opened, bytes(Data), failure(LinkState)
}

enum LinkState: String {
    case idle = "Brak połączenia"
    case scanning = "Wyszukiwanie…"
    case empty = "Nie wykryto adaptera"
    case choose = "Wybierz adapter"
    case opening = "Łączenie…"
    case verifying = "Test ELM327"
    case ready = "Adapter połączony"
    case retrying = "Ponawianie…"
    case bluetooth = "Włącz Bluetooth"
    case denied = "Zezwól na Bluetooth w ustawieniach"
    case unsupported = "Nieobsługiwany profil BLE"
    case network = "Sprawdź Wi-Fi, adres i dostęp do sieci lokalnej"
    case timeout = "Brak odpowiedzi"
    case lost = "Utracono połączenie"
    case invalid = "Nieprawidłowa odpowiedź ELM327"
}

struct Entry: Identifiable {
    let id = UUID()
    let time = Date()
    let state: LinkState
    let command: String
}

@MainActor
final class AdapterLink: ObservableObject, AdapterTransport {
    @Published var journal = Journal()
    @Published var live = LiveSession()
    var diagnosticTask: Task<Void, Never>?
    @Published private(set) var state = LinkState.idle
    @Published private(set) var devices = [Adapter]()
    @Published private(set) var saved: Adapter?
    @Published private(set) var active: Adapter?
    @Published private(set) var identity = ""
    @Published private(set) var voltage = ""
    @Published private(set) var bleReport = ""
    @Published private(set) var log = [Entry]()
    @Published var automatic = UserDefaults.standard.object(forKey: "autoLink") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(automatic, forKey: "autoLink")
            if !automatic && state == .retrying { disconnect() }
        }
    }
    private var channel: (any Channel)?
    private var deadline: Task<Void, Never>?
    private var schedule: Task<Void, Never>?
    private var stability: Task<Void, Never>?
    private var poll: Task<Void, Never>?
    private var attempts = 0
    private var generation = UUID()
    private var frame = ElmFrame()
    private typealias Job = (command: ELMCommand, callback: (String?) -> Void)
    private var pending = [Job]()
    private var current: Job?
    private var cooling = false
    private var firstActivation = true
    private var stoppedByUser = false
    var keepBLE: Bool {
        guard case .bluetooth? = active?.id else { return false }
        return UserDefaults.standard.bool(forKey:"backgroundBLE") && live.phase == .running
    }
    func pauseReadings() {
        stoppedByUser = true
        stopDiagnostics()
    }
    func enableReadings() { stoppedByUser = false }
    private var resumeDevice: Adapter?
    var busy: Bool { [.opening, .verifying, .retrying, .ready, .scanning].contains(state) }

    init() {
        if let data = UserDefaults.standard.data(forKey: "adapter") {
            saved = try? JSONDecoder().decode(Adapter.self, from: data)
        }
    }

    static func networkDevice(host: String, port: String) -> Adapter? {
        let octets = host.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4, octets.allSatisfy({ part in
            guard let byte = UInt8(part) else { return false }
            return String(byte) == String(part)
        }), let first = UInt8(octets[0]), let second = UInt8(octets[1]),
        first == 10 || (first == 192 && second == 168) ||
        (first == 172 && (16...31).contains(second)) || (first == 169 && second == 254),
        let p = UInt16(port), p > 0 else { return nil }
        return Adapter(id: .wifi(host: host, port: p), name: "Wi-Fi · \(host):\(p)")
    }

    private func record(_ status: LinkState, _ cmd: String = "") {
        if cmd.isEmpty { state = status }
        log.insert(Entry(state: status, command: cmd), at: 0)
        if log.count > 40 { log.removeLast() }
    }

    func clearLog() { log.removeAll(); bleReport = "" }
    func forget() {
        devices.removeAll()
        disconnect()
        UserDefaults.standard.removeObject(forKey: "adapter")
        saved = nil
    }
    func suspend() {
        let next = automatic ? (active ?? (state == .retrying ? saved : nil)) : nil
        let paused = stoppedByUser
        disconnect()
        resumeDevice = next
        stoppedByUser = paused
    }
    func resume() {
        let next = resumeDevice ?? (firstActivation ? saved : nil)
        firstActivation = false
        resumeDevice = nil
        guard automatic, state == .idle, let next else { return }
        begin(next)
    }
    func scan() {
        disconnect()
        devices.removeAll()
        record(.scanning)
        open(BLEChannel(), nil)
    }
    func stopScanning() {
        guard state == .scanning else { return }
        reset()
        record(devices.isEmpty ? .empty : .choose)
    }
    func connect(_ device: Adapter) {
        bleReport = ""
        stoppedByUser = false
        disconnect()
        begin(device)
    }
    private func begin(_ device: Adapter) {
        active = device
        record(.opening)
        switch device.id {
        case .wifi: open(WiFiChannel(), device.id)
        case .bluetooth: open(BLEChannel(), device.id)
        }
    }
    private func open(_ source: any Channel, _ endpoint: Endpoint?) {
        channel = source
        let token = generation
        source.event = { [weak self] event in
            guard let self, self.generation == token else { return }
            self.handle(event)
        }
        arm(endpoint == nil ? 10 : 24)
        source.start(endpoint)
    }
    private func arm(_ seconds: Int) {
        deadline?.cancel()
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            guard let self, !Task.isCancelled else { return }
            if self.state == .scanning { self.stopScanning() }
            else { self.fail(.timeout) }
        }
    }
    private func handle(_ event: LinkEvent) {
        switch event {
        case .bleTrace(let line):
            bleReport = String((bleReport + line + "\n").suffix(6000))
        case .found(let device):
            if !devices.contains(where: { $0.id == device.id }) { devices.append(device) }
        case .failure(let reason): fail(reason)
        case .opened:
            guard state == .opening else { return }
            record(.verifying)
            request(.identify) { [weak self] response in
                guard let self, let response else { return }
                let tags = ["ELM", "VLINK", "OBDLINK", "STN", "VGATE", "CARISTA", "VEEPEAK"]
                guard tags.contains(where: { response.contains($0) }) else { self.fail(.invalid); return }
                self.identity = String(response.prefix(64))
                self.format(.echoOff)
            }
        case .bytes(let data):
            guard let job = current else { return }
            let status = data.withUnsafeBytes { raw in
                elm_feed(&frame, raw.bindMemory(to: UInt8.self).baseAddress, raw.count)
            }
            if status == 0 { return }
            let parsed: String? = job.command.rawValue.withCString { echo in
                guard let payload = elm_payload(&frame, echo) else { return nil }
                return String(cString: payload)
            }
            let unsupportedReply = (state == .ready && frame.result == -2)
            let errorLabel = unsupportedReply ? String(cString: elm_error_label(&frame)) : "N/A"
            guard let response = parsed ?? (unsupportedReply ? "—" + errorLabel : nil) else { fail(.invalid); return }
            deadline?.cancel()
            current = nil
            cooling = true
            schedule = Task { [weak self] in
                guard let mode = self?.live.pace else { return }
                let delay = job.command.rawValue.hasPrefix("AT") ? 35 : (mode == 1 ? 110 : (mode == 2 ? 6 : (unsupportedReply ? 65 : 18)))
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
                guard let self, !Task.isCancelled else { return }
                self.cooling = false
                self.pump()
            }
            job.callback(response)
        }
    }
    private func format(_ command: ELMCommand) {
        request(command) { [weak self] value in
            guard let self, let value else { return }
            guard value == "OK" else { self.fail(.invalid); return }
            if command == .echoOff { self.format(.linefeedsOff); return }
            // Reset the retry budget only after a stable connection.
            self.stability?.cancel()
            self.stability = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
                self?.attempts = 0
            }
            self.saved = self.active
            if let device = self.saved, let data = try? JSONEncoder().encode(device) {
                UserDefaults.standard.set(data, forKey: "adapter")
            }
            self.record(.ready)
            self.checkVoltage()
            if !self.stoppedByUser { self.startDiagnostics(bus: .automatic, layout: .automatic) }
        }
    }
    private func checkVoltage() {
        request(.voltage) { [weak self] result in
            guard let self, let result else { return }
            let raw = result.replacingOccurrences(of: " ", with: "")
            guard raw.hasSuffix("V"), let number = Double(raw.dropLast()), (0...60).contains(number)
            else { self.voltage = "—"; self.heartbeat(); return }
            self.voltage = number.formatted(.number.precision(.fractionLength(1))) + " V"
            self.poll = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
                guard !Task.isCancelled, self?.state == .ready else { return }
                self?.checkVoltage()
            }
        }
    }
    private func heartbeat() {
        poll = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(20)) } catch { return }
            guard !Task.isCancelled, self?.state == .ready else { return }
            if self?.live.running == true { self?.heartbeat(); return }
            self?.request(.identify) { [weak self] answer in
                if answer != nil { self?.heartbeat() }
            }
        }
    }
    func request(_ command: ELMCommand, completion: @escaping (String?) -> Void) {
        guard state == .ready || state == .verifying, pending.count < 12 else { completion(nil); return }
        pending.append((command, completion))
        pump()
    }
    private func pump() {
        guard current == nil, !pending.isEmpty, !cooling, let channel else { return }
        let job = pending.removeFirst()
        if job.command == .eraseEmissions {
            #if os(iOS)
            guard UIApplication.shared.applicationState == .active else { job.callback(nil); pump(); return }
            #endif
            guard live.erasing, live.phase == .running, live.bus == .can11,
                  live.number(.rpm) == 0, live.number(.speed) == 0 else { job.callback(nil); pump(); return }
        }
        current = job
        frame = ElmFrame()
        record(state, job.command.rawValue)
        let longer = job.command == .supported || FaultScan.services.contains(job.command)
        arm(longer ? 15 : 5)
        channel.write(Data((job.command.rawValue + "\r").utf8))
    }
    private func reset() {
        stopDiagnostics()
        generation = UUID()
        deadline?.cancel(); schedule?.cancel(); poll?.cancel(); stability?.cancel()
        channel?.event = nil
        channel?.close()
        channel = nil
        let jobs = [current].compactMap { $0 } + pending
        pending.removeAll(); current = nil; cooling = false
        identity = ""; voltage = ""; active = nil
        state = .idle
        for job in jobs { job.callback(nil) }
    }
    func disconnect() {
        firstActivation = false
        let wasBusy = busy
        reset()
        attempts = 0
        resumeDevice = nil
        if wasBusy { record(.idle) }
    }
    private func fail(_ reason: LinkState) {
        let device = active
        reset()
        record(reason)
        if reason == .lost || reason == .timeout { announce("Utracono połączenie") }
        guard automatic, attempts < 3, let device,
              [.lost, .network, .timeout].contains(reason) else { return }
        attempts += 1
        let delay: Int = 1 << attempts
        record(.retrying)
        schedule = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            guard let self, !Task.isCancelled, self.automatic else { return }
            self.begin(device)
        }
    }
}
