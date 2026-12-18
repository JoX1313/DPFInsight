@MainActor final class AdapterLink {
    var live = LiveSession()
    var journal = Journal()
    var diagnosticTask: Task<Void,Never>?
    enum State { case ready }
    var state = State.ready
    func enableReadings() {}
    func announce(_ key: String) {}
    var sent = [ELMCommand]()
    var replies = [ELMCommand:String]()
    func request(_ cmd: ELMCommand, completion: (String?) -> Void) { sent.append(cmd); completion(cmd.rawValue.hasPrefix("AT") ? "OK" : (replies[cmd] ?? (cmd.rawValue.hasPrefix("22") ? "7F2231" : "—NO DATA"))) }
}
extension URL { static var applicationSupportDirectory: URL { URL(fileURLWithPath:FileManager.default.currentDirectoryPath) } }
