import TurnkeeperKit
import SwiftUI

/// What can be added to a fight, in a row under its XP budget, like a toolbar: creatures from the bestiary, a custom
/// creature, stat blocks copied from Pluck, and an event. Where they don't fit on one line, they go on to the next.
struct EncounterAddBar: View {
    let encounterID: UUID
    let label: String
    @Binding var isBrowsing: Bool
    @Binding var isAddingCustom: Bool
    @Binding var editingEvent: EncounterEvent?
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WrappingRow(spacing: 16, lineSpacing: 10) {
                Button("Add Creature…", systemImage: "plus") { isBrowsing = true }
                Button("Add Custom…", systemImage: "person.badge.plus") { isAddingCustom = true }
                    .accessibilityLabel("Add Custom Creature…")
                PasteButton(supportedContentTypes: StatBlockPasteboard.acceptedTypes) { providers in
                    model.importStatBlocks(from: providers, encounterID: encounterID, currentLabel: label)
                }
                addEvent
            }
            .labelStyle(.titleAndIcon)
            .font(.callout)
            .lineLimit(1)
            Text("Paste takes stat blocks copied from Pluck; you can also drop them here.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        // In a form, a tap anywhere in a row triggers every plain button in it; borderless ones answer only to theirs.
        .buttonStyle(.borderless)
    }

    private var addEvent: some View {
        Button("Add Event…", systemImage: "bell.badge") {
            editingEvent = EncounterEvent(label: "", trigger: .startOfRound)
        }
    }
}

/// Lays its views out left to right at their own size, going on to a new line where one doesn't fit.
struct WrappingRow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = place(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, place(subviews, width: bounds.width)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    /// Each view's frame: on the current line while it fits, else at the start of the next.
    func place(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        place(subviews.map { $0.sizeThatFits(.unspecified) }, width: width)
    }

    func place(_ sizes: [CGSize], width: CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var point = CGPoint.zero
        var lineHeight: CGFloat = 0
        for size in sizes {
            if point.x > 0, point.x + size.width > width {
                point = CGPoint(x: 0, y: point.y + lineHeight + lineSpacing)
                lineHeight = 0
            }
            frames.append(CGRect(origin: point, size: size))
            point.x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return frames
    }
}
