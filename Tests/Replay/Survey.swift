import Foundation
@main struct Survey {
    @MainActor static func main() async throws {
        for jetta in [false,true] {
            let link = AdapterLink()
            link.replies = [.supported:"410080000001",.speed:"410D00",.rpm:"410C0D08",.coolant:"410548",.egr:"416912003D00004200",.mil:"410181000000",.clearKm:"41310123",.stored:"43012463",.pendingCodes:"4700",.freezeCode:"4202002463",.freezeTemp:"42050048",.mapAir:"410B64",.inlet:"6211B20C3B"]
            if jetta {
                link.replies.merge([.calcA:"62114F06E3",.measuredA:"62114E0329",.distanceA:"6211560003B920",.oilVAG:"62179C0AAB",.regen:"418B53003000000157",.delta:"417A0100B400000000"]) { _,v in v }
            } else {
                link.replies.merge([.calcB:"6226090555",.measuredB:"621ABEFEC6",.distanceB:"621ABA042E",.oilVAG:"62179C0000",.regen:"418B03000000000000",.rawDelta:"6214F50007"]) { _,v in v }
            }
            link.startDiagnostics(bus:.automatic,layout:.automatic)
            for _ in 0..<300 {
                if link.live.phase == .running && link.live.scan == nil { link.live.rescan = true }
                if link.live.extendedDone && link.live.scan != nil { break }
                try await Task.sleep(for:.milliseconds(100))
            }
            let v = link.live
            precondition(v.extendedDone && v.profile == (jetta ? .a : .b))
            precondition(v.reason(.pulse1)?.contains("NRC 31") == true)
            precondition(v.reason(.distance) == nil)
            precondition(v.number(.distance) == (jetta ? 244 : 107))
            precondition(v.number(.oil) == (jetta ? 0 : nil))
            precondition(v.number(.mapAir) == 100 && v.status == .off)
            precondition(v.meanKm == (jetta ? 343 : nil))
            precondition(v.number(.pressure) == (jetta ? 18 : nil))
            precondition(v.scan?.groups["03"] == ["P2463"] && v.scan?.groups["07"] == [] && v.scan?.groups["0A"] == nil)
            precondition(v.scan?.counters?["0131"] == 291)
            precondition(v.scan?.freeze["ECT"] == "32 °C")
            if jetta {
                let route = ModuleRoute.all[0]
                precondition(ModuleRead(route,reply:"—NO DATA").codes == nil)
                precondition(ModuleRead(route,reply:"5902FF20020050").codes == [])
                link.replies[.readUDS] = "5902FF20020009"
                let begin = link.sent.count
                link.live.rescan = true
                link.live.wantSurvey = true
                for _ in 0..<400 {
                    if !link.live.busyTest { break }
                    try await Task.sleep(for:.milliseconds(10))
                }
                precondition(link.sent[begin...].firstIndex(of:.stored)! < link.sent.firstIndex(of:.readUDS)!)
                precondition(link.live.survey?.finished == true && link.live.survey?.responses == 44)
                precondition(link.live.survey?.modules.first?.codes == ["P2002-00 · 09"])
                precondition(link.sent.lastIndex(of:.rx11)! > link.sent.lastIndex(of:.readUDS)!)
                for stopped in [false,true] {
                    link.replies[.rpm] = stopped ? "410C0000" : "410C0D08"
                    link.replies[.eraseEmissions] = "44"
                    link.live.eraseRequest = Date()
                    for _ in 0..<400 {
                        if !link.live.busyTest { break }
                        try await Task.sleep(for:.milliseconds(10))
                    }
                    precondition(link.sent.filter { $0 == .eraseEmissions }.count == (stopped ? 1 : 0))
                }
                precondition(link.live.clearOutcome == .acknowledged)
                precondition(link.sent.lastIndex(of:.stored)! > link.sent.lastIndex(of:.eraseEmissions)!)
                link.replies[.speed] = "410D05"
                link.live.wantSurvey = true
                for _ in 0..<400 {
                    if link.live.surveyBlocked { break }
                    try await Task.sleep(for:.milliseconds(10))
                }
                precondition(link.live.surveyBlocked && link.sent.filter { $0 == .readUDS }.count == 44)
                print("Simulated UDS survey, motion gate, erase guard and reread OK")
            }
            link.stopDiagnostics()
            precondition(link.journal.ledger.reports.first?.detail?.contains("DPF-REPLAY-1") == true)
            print("Synthetic survey",v.profile.rawValue,"OK")
        }
    }
}
