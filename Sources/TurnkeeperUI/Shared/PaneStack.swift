import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The board's right half: the battle card over two notes panes, with grips to drag between them. A notes
/// pane dragged small collapses to its header, and a tap on the header opens it; double-tapping a grip
/// resets the split. The layout is kept per device.
struct PaneStack<Card: View, CreatureNotes: View, EncounterNotes: View>: View {
    @Binding private var layout: SplitLayout
    private let visible: Set<Int>
    private let titles: [Int: String]
    // Built once, so that a drag lays them out anew without building them anew.
    private let card: Card
    private let creatureNotes: CreatureNotes
    private let encounterNotes: EncounterNotes
    /// The drag under way. A canceled one is undone by itself, and only letting go changes the layout.
    @GestureState private var dragged: PaneDrag?

    init(layout: Binding<SplitLayout>, visible: Set<Int>, titles: [Int: String], @ViewBuilder card: () -> Card,
         @ViewBuilder creatureNotes: () -> CreatureNotes, @ViewBuilder encounterNotes: () -> EncounterNotes) {
        _layout = layout
        self.visible = visible
        self.titles = titles
        self.card = card()
        self.creatureNotes = creatureNotes()
        self.encounterNotes = encounterNotes()
    }

    static var gripHeight: CGFloat { 20 }
    /// The stack stays where it is while a grip moves, so a drag is measured in it.
    private static var space: String { "PaneStack" }

    var body: some View {
        GeometryReader { geometry in
            let shown = [SplitLayout.card, SplitLayout.creatureNotes, SplitLayout.encounterNotes]
                .filter { visible.contains($0) }
            let total = Double(geometry.size.height - CGFloat(shown.count - 1) * Self.gripHeight)
            let heights = SplitLayout.rounded(heights(total: total))
            VStack(spacing: 0) {
                ForEach(shown, id: \.self) { pane in
                    if let above = shown.last(where: { $0 < pane }) {
                        grip(above: above, below: pane, total: total)
                    }
                    content(pane).frame(height: max(0, heights[pane]))
                }
            }
        }
        .coordinateSpace(.named(Self.space))
    }

    /// None when a pane came or went during the drag: its handle is of panes that aren't all there.
    private var drag: PaneDrag? { dragged?.handle.visible == visible ? dragged : nil }

    private func heights(total: Double) -> [Double] {
        guard let drag else { return layout.heights(total: total, visible: visible) }
        return layout.heights(whileDragging: drag.handle, by: drag.distance, total: total)
    }

    /// A pane beside the grip being dragged shows what it has room for.
    private func isCollapsed(_ pane: Int) -> Bool {
        layout.collapsed.contains(pane) && drag?.handle.above != pane && drag?.handle.below != pane
    }

    @ViewBuilder
    private func content(_ pane: Int) -> some View {
        switch pane {
        case SplitLayout.card: card
        case SplitLayout.creatureNotes: notesPane(pane, content: creatureNotes)
        default: notesPane(pane, content: encounterNotes)
        }
    }

    private func notesPane<Content: View>(_ pane: Int, content: Content) -> some View {
        let isCollapsed = isCollapsed(pane)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                withAnimation { layout.toggle(pane) }
            } label: {
                Label(titles[pane] ?? "", systemImage: isCollapsed ? "chevron.right" : "chevron.down")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !isCollapsed { content }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .skinPanel { $0.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)) }
    }

    private func grip(above: Int, below: Int, total: Double) -> some View {
        let handle = SplitLayout.Handle(above: above, below: below, visible: visible)
        return Capsule()
            .fill(.white.opacity(0.5))
            .frame(width: 44, height: 5)
            .frame(maxWidth: .infinity, minHeight: Self.gripHeight, maxHeight: Self.gripHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .named(Self.space))
                    .updating($dragged) { value, dragged, _ in
                        dragged = PaneDrag(handle: handle, distance: value.translation.height)
                    }
                    .onEnded { settle(handle, by: $0.translation.height, total: total) }
            )
            .onTapGesture(count: 2) { withAnimation { layout.reset() } }
            .accessibilityLabel("Resize")
            .accessibilityHint("Drag to resize the card and notes; double-tap to reset")
            #if os(macOS)
            .pointerStyle(.rowResize)
            #endif
    }

    /// Keeps the split a drag ended with. A pane that collapses or opens does it here, animated.
    private func settle(_ handle: SplitLayout.Handle, by distance: Double, total: Double) {
        guard handle.visible == visible else { return }
        var settled = layout
        settled.drag(above: handle.above, below: handle.below, by: distance, total: total, visible: handle.visible)
        // A pane that ends up collapsed shrinks from where the drag left it, also when it was collapsed before.
        let collapses = settled.collapsed.contains(handle.above) || settled.collapsed.contains(handle.below)
        withAnimation(collapses || settled.collapsed != layout.collapsed ? .default : nil) { layout = settled }
    }
}

/// A grip on its way.
private struct PaneDrag: Equatable {
    let handle: SplitLayout.Handle
    let distance: Double
}

/// A `SplitLayout` saved per device as JSON in user defaults; a layout preference, not library data.
struct StoredSplitLayout: DynamicProperty {
    @AppStorage("cardNotesSplit") private var stored = ""

    var wrappedValue: SplitLayout {
        get { (try? JSONDecoder().decode(SplitLayout.self, from: Data(stored.utf8))) ?? SplitLayout() }
        nonmutating set {
            stored = (try? JSONEncoder().encode(newValue)).flatMap { String(bytes: $0, encoding: .utf8) } ?? ""
        }
    }

    var projectedValue: Binding<SplitLayout> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0 })
    }
}
