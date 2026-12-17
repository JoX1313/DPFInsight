import SwiftUI
import ActivityKit
import WidgetKit

private struct Glance: View {
    @Environment(\.activityFamily) private var family
    let context: ActivityViewContext<DPFAttributes>
    var body: some View {
        let data = context.state
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: data.burning ? "flame.fill" : "wind").foregroundStyle(.orange)
                Text(context.isStale ? "DPF · —" : data.title).font(.headline).lineLimit(1).minimumScaleFactor(0.65)
                Spacer()
                Text(data.time, style:.time).font(.caption).foregroundStyle(.secondary)
            }
            if !context.isStale {
                HStack {
                    Text(data.soot)
                    Spacer()
                    Text(data.heat).foregroundStyle(.orange)
                    if family != .small { Spacer(); Text(data.distance) }
                }.monospacedDigit().font(.title3.bold()).lineLimit(1).minimumScaleFactor(0.65)
            }
        }.padding(family == .small ? 6 : 14)
    }
}

@main
struct DPFIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DPFAttributes.self) { context in
            Glance(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.isStale ? "—" : context.state.soot).monospacedDigit()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.isStale ? "—" : context.state.heat).foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.isStale ? "DPF · —" : context.state.title)
                        Spacer()
                        Text(context.state.time,style:.time).font(.caption)
                    }
                }
            } compactLeading: {
                Image(systemName: context.isStale ? "clock" : (context.state.burning ? "flame.fill" : "wind")).foregroundStyle(.orange)
            } compactTrailing: {
                Text(context.isStale ? "—" : (context.state.burning ? context.state.heat : context.state.soot))
                    .monospacedDigit().font(.caption2).minimumScaleFactor(0.7)
            } minimal: {
                Image(systemName: context.isStale ? "clock" : (context.state.burning ? "flame.fill" : "wind")).foregroundStyle(.orange)
            }
        }.supplementalActivityFamilies([.small])
    }
}
