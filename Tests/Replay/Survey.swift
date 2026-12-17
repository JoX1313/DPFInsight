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
                if link.live.extendedDone { break }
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
            link.stopDiagnostics()
            precondition(link.journal.ledger.reports.first?.detail?.contains("DPF-REPLAY-1") == true)
            print("Synthetic survey",v.profile.rawValue,"OK")
        }
    }
}
