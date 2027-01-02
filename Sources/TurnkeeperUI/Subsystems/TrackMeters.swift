import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// The encounter's totals: each one's name, what is left of it, and its thresholds, lit once reached.
struct TrackMeters: View {
    let controller: SubsystemController

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(controller.run.plan.tracks) { track in
                TrackMeter(controller: controller, track: track)
            }
            if controller.run.plan.kind == .infiltration { EdgeMeter(controller: controller) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .skinBar { $0.background(.bar) }
    }
}

private struct TrackMeter: View {
    let controller: SubsystemController
    let track: PointTrack

    private var isSumOfTopics: Bool { controller.run.plan.kind == .research && track.role == .party }

    var body: some View {
        HStack(spacing: 12) {
            Text(track.name).font(.headline).lineLimit(2)
            if isSumOfTopics {
                // Research's total is the sum of its topics: change a topic instead.
                Text("\(controller.run.points(at: .track(track.id)))").font(.title3.monospacedDigit().bold())
                    .accessibilityLabel("\(track.name) \(controller.run.points(at: .track(track.id)))")
            } else {
                AdjustablePoints(name: track.name, value: controller.run.points(at: .track(track.id)),
                                 gauge: controller.run.gauge(for: track)) { amount in
                    controller.adjust(.track(track.id), by: amount)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(track.thresholds.sorted { $0.points < $1.points }) { threshold in
                        ThresholdChip(threshold: threshold, isReached: controller.run.reached.contains(threshold.id))
                    }
                }
            }
        }
    }
}

/// An infiltration's Edge Points left, which the GM changes by hand as the party gains or loses them.
private struct EdgeMeter: View {
    let controller: SubsystemController

    var body: some View {
        HStack(spacing: 12) {
            Text("Edge Points").font(.headline)
            AdjustablePoints(name: "Edge Points", value: controller.run.edgesLeft.count, gauge: nil) { amount in
                controller.change { $0.changeEdges(by: amount) }
            }
        }
    }
}

/// A threshold's points; its note shows on hover.
private struct ThresholdChip: View {
    let threshold: Threshold
    let isReached: Bool

    var body: some View {
        Text("\(threshold.points)")
            .font(.caption.monospacedDigit().bold())
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .skinChip(isReached ? .color(0xA85510) : .standard) {
                $0.background(isReached ? AnyShapeStyle(.orange) : AnyShapeStyle(.quaternary), in: Capsule())
                    .foregroundStyle(isReached ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
            }
            .help(threshold.note)
            .accessibilityLabel("Threshold \(threshold.points)")
            .accessibilityValue(isReached ? "Reached" : "Not reached")
    }
}
