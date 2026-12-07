import BattleCards
import PaintedSkins
import SwiftUI

/// A Starfinder row of the planner as a Starfinder card's terminal plate (tabletop-kit's `TerminalPlate`): an
/// elongated hexagon of near-black glass with scanlines and a cyan edge, and glowing type: the card front's Roboto
/// Condensed, in the planner's case (Stephen 2026-12-06: no capitals, condensed rather than monospaced). The selected
/// row is lit, with a cursor after its name (`PlannerName`).
struct TerminalRow: ViewModifier {
    static let cyan = Color(red: 0x3F / 255, green: 0xD4 / 255, blue: 0xF0 / 255)

    /// The body text's size, which an indented row's name keeps, as the Add rows beside it do.
    #if os(macOS)
    static let bodySize: CGFloat = 13
    #else
    static let bodySize: CGFloat = 17
    #endif

    let isSelected: Bool
    let indent: CGFloat
    @Environment(\.skin) private var skin
    @Environment(\.plannerRowGround) private var ground

    func body(content: Content) -> some View {
        content
        .environment(\.showsTerminalCursor, isSelected)
        .font(PlannerRow.font(indent: indent))
        // A long name wraps rather than losing its end in the narrow Campaigns column.
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(Self.cyan)
        .shadow(color: Self.cyan.opacity(isSelected ? 0.8 : 0.6), radius: 2)
        .shadow(color: Self.cyan.opacity(isSelected ? 0.5 : 0.3), radius: 5)
        .padding(.vertical, 6)
        .padding(.horizontal, 14)
        .listRowInsets(EdgeInsets(top: 3, leading: 12 + indent, bottom: 3, trailing: 12))
        .listRowBackground(plate)
        .listRowSeparator(.hidden)
    }

    /// On the background's ground, which hides the list's own selection beside the plate and past its points.
    private var plate: some View {
        TerminalPlateShape()
            .fill(isSelected ? Color(red: 0.05, green: 0.17, blue: 0.21) : Color(red: 0.02, green: 0.07, blue: 0.08))
            .overlay { TerminalScanlines().clipShape(TerminalPlateShape()) }
            .overlay {
                TerminalPlateShape().stroke(Self.cyan.opacity(isSelected ? 1 : 0.55), lineWidth: 1.5)
                    .shadow(color: Self.cyan.opacity(isSelected ? 0.6 : 0), radius: 3)
            }
            .padding(.vertical, 3)
            .padding(.leading, 12 + indent)
            .padding(.trailing, 12)
            .background(ground ?? skin.rowGround)
    }
}

/// A hexagon as wide as it needs to be, its ends pointed at half its height.
struct TerminalPlateShape: Shape {
    func path(in rect: CGRect) -> Path {
        let point = rect.height / 2
        return Path { path in
            path.addLines([CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.minX + point, y: rect.minY),
                           CGPoint(x: rect.maxX - point, y: rect.minY), CGPoint(x: rect.maxX, y: rect.midY),
                           CGPoint(x: rect.maxX - point, y: rect.maxY), CGPoint(x: rect.minX + point, y: rect.maxY)])
            path.closeSubpath()
        }
    }
}

/// A screen's faint horizontal lines.
private struct TerminalScanlines: View {
    var body: some View {
        Canvas { context, size in
            var line: CGFloat = 0
            while line < size.height {
                context.fill(Path(CGRect(x: 0, y: line, width: size.width, height: 1)),
                             with: .color(TerminalRow.cyan.opacity(0.08)))
                line += 3
            }
        }
    }
}

extension EnvironmentValues {
    /// Whether a row's name ends in a terminal's cursor: a selected Starfinder row's does.
    @Entry var showsTerminalCursor = false
}

/// A row's name in the planner. On a selected terminal plate it ends in a cursor, after its last letter however it
/// wraps; VoiceOver reads the name alone.
struct PlannerName: View {
    let name: String
    @Environment(\.showsTerminalCursor) private var showsCursor

    init(_ name: String) { self.name = name }

    var body: some View {
        if showsCursor {
            Text("\(name)\(Text(verbatim: "_"))").accessibilityLabel(name)
        } else {
            Text(name)
        }
    }
}
