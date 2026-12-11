import TurnkeeperKit
import SwiftUI

/// The session's steps in a row, Playing → To report → Handed to HQ → Reported, with the one it is at marked
/// (R14.2). Steps it went through show a check; Handed to HQ, which a session reported by the GM skips, shows as
/// skipped. Where the row doesn't fit, only the current step shows. It reads as "Step" with the current step's
/// name, as the plain text before it did.
struct OrgPlayStepStrip: View {
    let session: OrgPlaySession

    var body: some View {
        LabeledContent("Step") {
            ViewThatFits(in: .horizontal) {
                strip
                Text(session.step.title).fontWeight(.semibold)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step")
        .accessibilityValue(session.step.title)
        .accessibilityIdentifier("sessionStep")
    }

    private var strip: some View {
        HStack(spacing: 6) {
            ForEach(Array(OrgPlaySession.Step.ordered.enumerated()), id: \.offset) { index, step in
                if index > 0 {
                    Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                }
                StepMark(step: step, state: state(of: step))
            }
        }
        .fixedSize()
    }

    private func state(of step: OrgPlaySession.Step) -> StepMark.State {
        if step == session.step { return .current }
        guard step.rank < session.step.rank else { return .ahead }
        return step == .handedIn && session.handedInAt == nil ? .skipped : .done
    }
}

/// One step of the strip: the current one in a tinted capsule, done ones with a check, the rest dimmed.
private struct StepMark: View {
    enum State { case done, current, skipped, ahead }

    let step: OrgPlaySession.Step
    let state: State

    var body: some View {
        switch state {
        case .current:
            Text(step.title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.accentColor.opacity(0.18), in: Capsule())
                .foregroundStyle(Color.accentColor)
        case .done:
            Label(step.title, systemImage: "checkmark").font(.caption).foregroundStyle(.secondary)
        case .skipped:
            Text(step.title).font(.caption).strikethrough().foregroundStyle(.tertiary)
        case .ahead:
            Text(step.title).font(.caption).foregroundStyle(.tertiary)
        }
    }
}

extension OrgPlaySession.Step {
    /// The steps in the order a session goes through them.
    static let ordered: [Self] = [.playing, .toReport, .handedIn, .reported]

    /// Where the step is in that order.
    var rank: Int { Self.ordered.firstIndex(of: self) ?? 0 }
}
