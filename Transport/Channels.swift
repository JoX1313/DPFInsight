import Foundation
import CoreBluetooth
import Network

struct GATTLayout {
    let service: CBUUID
    let rx: CBUUID
    let tx: CBUUID
    init(_ service: String, _ rx: String, _ tx: String) {
        self.service = CBUUID(string: service)
        self.rx = CBUUID(string: rx)
        self.tx = CBUUID(string: tx)
    }
    // Vgate UART shares a single characteristic for RX and TX.
    static let known = [
        GATTLayout("E7810A71-73AE-499D-8C15-FAA9AEF0C3F2",
                   "BEF8D6C9-9C21-4C9E-B632-BD58C1009F9F",
                   "BEF8D6C9-9C21-4C9E-B632-BD58C1009F9F"),
        GATTLayout("18F0", "2AF0", "2AF1"),
        GATTLayout("FFE0", "FFE1", "FFE2"),
        GATTLayout("FFF0", "FFF1", "FFF2"),
        GATTLayout("FFE0", "FFE1", "FFE1"),
        GATTLayout("18F0", "18F1", "18F2"),
        GATTLayout("FFE0", "FFE4", "FFE9"),
        GATTLayout("6E400001-B5A3-F393-E0A9-E50E24DCCA9E",
                   "6E400003-B5A3-F393-E0A9-E50E24DCCA9E",
                   "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    ]
}

@MainActor
final class BLEChannel: NSObject, Channel, @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    var event: ((LinkEvent) -> Void)?
    private var manager: CBCentralManager?
    private var target: UUID?
    private var peer: CBPeripheral?
    private var tx: CBCharacteristic?
    private var rx: CBCharacteristic?
    private var waiting: Data?
    private var services = [CBService]()
    private var candidates = [(CBCharacteristic, CBCharacteristic)]()
    private var opened = false
    private func trace(_ line: String) { event?(.bleTrace(line)) }

    func start(_ endpoint: Endpoint?) {
        if case .bluetooth(let id)? = endpoint { target = id }
        manager = CBCentralManager(delegate: self, queue: .main)
    }
    func close() {
        manager?.delegate = nil
        if manager?.isScanning == true { manager?.stopScan() }
        if let peer {
            peer.delegate = nil
            if manager?.state == .poweredOn { manager?.cancelPeripheralConnection(peer) }
        }
        manager = nil; peer = nil; rx = nil; tx = nil; waiting = nil
        services.removeAll(); candidates.removeAll(); opened = false
    }
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if let target, let known = central.retrievePeripherals(withIdentifiers: [target]).first {
                attach(known)
            } else {
                central.scanForPeripherals(withServices: nil)
            }
        case .unknown: break
        case .unauthorized: event?(.failure(.denied))
        case .resetting: event?(.failure(.lost))
        default: event?(.failure(.bluetooth))
        }
    }
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if let target {
            if target == peripheral.identifier && peer == nil { attach(peripheral) }
            return
        }
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        let advertised = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let tags = ["VLINK", "VGATE", "ELM", "OBD", "ICAR", "VEEPEAK", "CARISTA", "STN"]
        guard tags.contains(where: { name.uppercased().contains($0) }) ||
            GATTLayout.known.contains(where: { advertised.contains($0.service) }) else { return }
        let suffix = String(peripheral.identifier.uuidString.suffix(4))
        event?(.found(Adapter(id: .bluetooth(peripheral.identifier),
                              name: String(name.isEmpty ? "BLE" : name.prefix(32).description) + " · " + suffix)))
    }
    private func attach(_ peripheral: CBPeripheral) {
        manager?.stopScan()
        peer = peripheral
        peripheral.delegate = self
        manager?.connect(peripheral)
    }
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        trace("GATT 0.10.0")
        peripheral.discoverServices(nil)
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        event?(.failure(.lost))
    }
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        event?(.failure(.lost))
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            trace("SERVICES error " + String((error as NSError).code))
            event?(.failure(.lost))
            return
        }
        let all = peripheral.services ?? []
        let ids = GATTLayout.known.map { $0.service }
        // Inspect the selected device, but subscribe/write only on known UUID pairs.
        services = all.sorted {
            (ids.firstIndex(of: $0.uuid) ?? Int.max) < (ids.firstIndex(of: $1.uuid) ?? Int.max)
        }
        trace("SVC " + all.map { $0.uuid.uuidString }.joined(separator: ","))
        nextService()
    }
    private func nextService() {
        guard let peer, !opened else { return }
        if !candidates.isEmpty {
            let pair = candidates.removeFirst()
            rx = pair.0
            tx = pair.1
            trace("RX " + pair.0.uuid.uuidString + " TX " + pair.1.uuid.uuidString)
            peer.setNotifyValue(true, for: pair.0)
            return
        }
        guard !services.isEmpty else {
            trace("NO_USABLE_CHANNEL")
            event?(.failure(.unsupported))
            return
        }
        peer.discoverCharacteristics(nil, for: services.removeFirst())
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard peripheral === peer, !opened else { return }
        if let error {
            trace(service.uuid.uuidString + " error " + String((error as NSError).code))
            nextService()
            return
        }
        let list = service.characteristics ?? []
        let summary = list.map { item in
            item.uuid.uuidString + "/0x" + String(item.properties.rawValue, radix: 16)
        }
        trace(service.uuid.uuidString + " " + summary.joined(separator: " "))
        for layout in GATTLayout.known where layout.service == service.uuid {
            guard let input = list.first(where: { $0.uuid == layout.rx }),
                  let output = list.first(where: { $0.uuid == layout.tx }),
                  !input.properties.intersection([.notify, .indicate]).isEmpty,
                  !output.properties.intersection([.write, .writeWithoutResponse]).isEmpty else { continue }
            candidates.append((input, output))
        }
        nextService()
    }
    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === peer, characteristic === rx else { return }
        if error == nil && characteristic.isNotifying {
            guard !opened else { return }
            opened = true
            trace("NOTIFY OK")
            event?(.opened)
        } else {
            trace("NOTIFY error " + String((error as NSError?)?.code ?? -1))
            if opened { event?(.failure(.lost)); return }
            rx = nil
            tx = nil
            nextService()
        }
    }
    func write(_ data: Data) {
        guard let peer, let tx else { event?(.failure(.lost)); return }
        let mode: CBCharacteristicWriteType = tx.properties.contains(.write) ? .withResponse : .withoutResponse
        guard data.count <= peer.maximumWriteValueLength(for: mode) else { event?(.failure(.invalid)); return }
        if mode == .withoutResponse && !peer.canSendWriteWithoutResponse { waiting = data; return }
        peer.writeValue(data, for: tx, type: mode)
    }
    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        if let data = waiting { waiting = nil; write(data) }
    }
    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if error != nil { event?(.failure(.lost)) }
    }
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic === rx else { return }
        guard error == nil, let data = characteristic.value else { event?(.failure(.lost)); return }
        event?(.bytes(data))
    }
}

@MainActor
final class WiFiChannel: Channel {
    var event: ((LinkEvent) -> Void)?
    private var socket: NWConnection?
    func start(_ endpoint: Endpoint?) {
        guard case let .wifi(host, number)? = endpoint, let port = NWEndpoint.Port(rawValue: number),
              AdapterLink.networkDevice(host: host, port: String(number)) != nil else {
            event?(.failure(.network)); return
        }
        let options = NWParameters.tcp
        options.requiredInterfaceType = .wifi
        let client = NWConnection(host: NWEndpoint.Host(host), port: port, using: options)
        socket = client
        client.stateUpdateHandler = { [weak self] state in
            DispatchQueue.main.async {
                guard let self, self.socket != nil else { return }
                switch state {
                case .ready: self.receive(); self.event?(.opened)
                case .failed: self.event?(.failure(.network))
                case .waiting(let error):
                    if case .posix(.EACCES) = error { self.event?(.failure(.network)) }
                default: break
                }
            }
        }
        client.start(queue: .main)
    }
    private func receive() {
        socket?.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, done, error in
            DispatchQueue.main.async {
                guard let self, self.socket != nil else { return }
                if let data, !data.isEmpty { self.event?(.bytes(data)) }
                if done || error != nil { self.event?(.failure(.lost)) }
                else { self.receive() }
            }
        }
    }
    func write(_ data: Data) {
        socket?.send(content: data, completion: .contentProcessed { [weak self] error in
            if error != nil { DispatchQueue.main.async { self?.event?(.failure(.lost)) } }
        })
    }
    func close() {
        socket?.stateUpdateHandler = nil
        socket?.cancel()
        socket = nil
    }
}
