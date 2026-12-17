import ActivityKit
import Foundation

struct DPFAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var soot: String
        var heat: String
        var distance: String
        var burning: Bool
        var time: Date
    }
}
