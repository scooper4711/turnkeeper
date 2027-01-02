import FightRules
import PaintedSkins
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
                add(Button("Add Creature…", systemImage: "plus") { isBrowsing = true })
                add(Button("Add Custom…", systemImage: "person.badge.plus") { isAddingCustom = true })
                    .accessibilityLabel("Add Custom Creature…")
                // The system's own button keeps its own style.
                PasteButton(supportedContentTypes: StatBlockPasteboard.acceptedTypes) { providers in
                    model.importStatBlocks(from: providers, encounterID: encounterID, currentLabel: label)
                }
                .labelStyle(.titleAndIcon)
                .font(.callout)
                .accessibilityIdentifier("encounter.pasteStatBlocks")
                add(addEvent)
            }
            Text("Paste takes stat blocks copied from Pluck; you can also drop them here.")
                .font(.caption)
                .quiet()
        }
    }

    /// One of the row's own buttons. Bordered: in a form, a tap anywhere in a row triggers every plain button in it,
    /// and on the Mac a borderless one is drawn as plain gray text that looks disabled beside Paste (#217). Painted,
    /// on the skin's plate, whose style is the button's own and so wins over the bordered one.
    private func add(_ button: some View) -> some View {
        button
            .paintedButton()
            .buttonStyle(.bordered)
            .controlSize(.small)
            .labelStyle(.titleAndIcon)
            .font(.callout)
            .lineLimit(1)
    }

    private var addEvent: some View {
        Button("Add Event…", systemImage: "bell.badge") {
            editingEvent = EncounterEvent(label: "", trigger: .startOfRound)
        }
    }
}

/// Lays its views out left to right at their own size, going on to a new line where one doesn't fit. Views are
/// centered in their line's height, and one wider than the row gets the row's width, so it truncates, not runs off.
struct WrappingRow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = place(sizes(subviews, width: proposal.width), width: proposal.width ?? .infinity)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = place(sizes(subviews, width: bounds.width), width: bounds.width)
        for (subview, frame) in zip(subviews, frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    /// Each view's size: its own, or the row's width where it is wider.
    private func sizes(_ subviews: Subviews, width: CGFloat?) -> [CGSize] {
        subviews.map { subview in
            let ideal = subview.sizeThatFits(.unspecified)
            guard let width, ideal.width > width else { return ideal }
            return subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
        }
    }

    /// Each view's frame: on the current line while it fits, else at the start of the next; centered in its line.
    func place(_ sizes: [CGSize], width: CGFloat) -> [CGRect] {
        var lines: [[Int]] = [[]]
        var lineWidth: CGFloat = 0
        for (index, size) in sizes.enumerated() {
            if !(lines.last ?? []).isEmpty, lineWidth + spacing + size.width > width {
                lines.append([])
                lineWidth = 0
            }
            lineWidth += (lines[lines.count - 1].isEmpty ? 0 : spacing) + size.width
            lines[lines.count - 1].append(index)
        }
        var frames = Array(repeating: CGRect.zero, count: sizes.count)
        var top: CGFloat = 0
        for line in lines where !line.isEmpty {
            let height = line.map { sizes[$0].height }.max() ?? 0
            var left: CGFloat = 0
            for index in line {
                let size = sizes[index]
                frames[index] = CGRect(origin: CGPoint(x: left, y: top + (height - size.height) / 2), size: size)
                left += size.width + spacing
            }
            top += height + lineSpacing
        }
        return frames
    }
}
