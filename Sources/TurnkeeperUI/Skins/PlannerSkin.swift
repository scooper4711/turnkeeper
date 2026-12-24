import BattleCards
import Bestiary
import PaintedSkins
import SwiftUI

// How the planner wears the skins (#223, R11.7). The Campaigns column lies on a neutral ground, each game's campaigns
// in their own game's skin; the columns to its right take the selected campaign's. Flat is the system's own drawing.
// Modeled on Chronicle Keeper's `Skins.swift`; the helpers both apps share are the kit's (tabletop-kit#152).

extension View {
    /// The skin's background behind a column, as a plain list on iOS. The bar stays clear over it: a filled one covers
    /// the iPad's large title, and the Mac's one toolbar spans the neutral Campaigns column too.
    func plannerPage() -> some View {
        modifier(PlannerPage())
    }

    /// The Campaigns column's ground: the same whichever campaign is selected.
    func neutralSidebar() -> some View {
        modifier(NeutralSidebar())
    }

    /// A row of a planner list on its skin's plate or banner. `indent` sets it under the row above; Flat moves the
    /// row's content as before, painted the plate itself.
    func plannerRow(selected isSelected: Bool, look: SkinRowLook = .plate, indent: CGFloat = 0) -> some View {
        modifier(PlannerRow(isSelected: isSelected, look: look, indent: indent))
    }

    /// A list's section title on the ground, in its ink.
    func plannerListTitle() -> some View {
        modifier(PlannerListTitle())
    }

    /// A row that only adds something: on the ground, not on a plate, in the ground's accent.
    func plannerAddRow(indent: CGFloat = 0) -> some View {
        modifier(PlannerAddRow(indent: indent))
    }

    /// A game's header over its campaigns, in the game's skin. Flat, the list's own header.
    func gameHeader() -> some View {
        modifier(GameHeader())
    }

    /// A sheet opened from the planner, drawn as before until it is painted in its own phase (#223).
    func unpaintedSheet() -> some View {
        environment(\.skin, .flat)
    }
}

extension EnvironmentValues {
    /// What a painted row lays under its plate, to hide the list's own selection: the Campaigns column's neutral
    /// ground there, else the skin's background color.
    @Entry var plannerRowGround: Color?
}

extension Skin {
    /// The color under a painted row's plate where nothing else is set.
    var rowGround: Color { face(.background)?.ground.color ?? .clear }
}

extension Game {
    /// The name over the game's campaigns in the Campaigns column.
    var title: String { self == .starfinder ? "Starfinder" : "Pathfinder" }
}

/// The painted row's room: Starship's plates are hexagons, whose points take more room than a stone's ends.
private extension Skin {
    var rowRoom: CGFloat {
        switch id {
        case .flat: 0
        case .starship: 18
        default: 8
        }
    }
}

private struct PlannerPage: ViewModifier {
    @Environment(\.skin) private var skin
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            content
                .skinnedPage(bar: .clear)
                // The page's ground is dark in either appearance: the system's own text over it (the column's large
                // title) must be light in light mode too (#277).
                .environment(\.colorScheme, skin.face(.background)?.colorScheme ?? colorScheme)
                #if os(iOS)
                .listStyle(.plain)
                #endif
        }
    }
}

private struct NeutralSidebar: ViewModifier {
    /// The mock-ups' column: a dark gray of no game's color.
    static let ground = Color(red: 0x17 / 255, green: 0x19 / 255, blue: 0x1E / 255)
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            content
                .scrollContentBackground(.hidden)
                .background { Self.ground.ignoresSafeArea() }
                .environment(\.plannerRowGround, Self.ground)
                #if os(iOS)
                // The plate shows the selection; the iPad's focused list would fill the row around it in the tint.
                // The toolbar is attached outside, so its buttons keep theirs.
                .tint(.clear)
                .listStyle(.plain)
                .toolbarBackground(Self.ground, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                #endif
        }
    }
}

struct PlannerRow: ViewModifier {
    let isSelected: Bool
    let look: SkinRowLook
    let indent: CGFloat
    @Environment(\.skin) private var skin
    @Environment(\.plannerRowGround) private var ground

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content.padding(.leading, indent)
        } else if skin.id == .starship {
            content.modifier(TerminalRow(isSelected: isSelected, indent: indent))
        } else if indent == 0 {
            content
                .font(PlannerRow.font(indent: indent))
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 6)
                .padding(.horizontal, skin.rowRoom)
                .listRowInsets(EdgeInsets(top: 3, leading: 12, bottom: 3, trailing: 12))
                .skinListRow(isSelected ? .selected : .waiting, look: look) { $0 }
                .listRowSeparator(.hidden)
        } else {
            indented(content)
        }
    }

    /// A row under another: its plate starts at the indent, so it reads as part of the row above. A list row's own
    /// background spans the whole row on the Mac, so the plate is drawn inside it, moved over.
    private func indented(_ content: Content) -> some View {
        content
            .font(PlannerRow.font(indent: indent))
            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 6)
            .padding(.horizontal, skin.rowRoom)
            .listRowInsets(EdgeInsets(top: 3, leading: 12 + plateIndent, bottom: 3, trailing: 12))
            .skinInk(on: slot)
            .listRowBackground(background)
            .listRowSeparator(.hidden)
    }

    /// The plate on the background's ground, as `skinListRow` lays it, which hides the list's own selection beside
    /// the plate and through its open edges. A selected strip is pulled out from its siblings and edged (#277).
    private var background: some View {
        Color.clear.skinFace(slot) { $0 }
            .overlay { if isSelected { SelectedStripEdge(look: look) } }
            .padding(.leading, plateIndent)
            .background(ground ?? skin.rowGround)
    }

    /// Where an indented row's plate starts: a selected one sticks out to the left of the strips around it, so the
    /// selection shows by its place as well as its color.
    private var plateIndent: CGFloat {
        isSelected ? max(indent - SelectedStripEdge.pullOut, 0) : indent
    }

    /// A painted row's type: Roboto Condensed, the stand-in for the Good OT of Paizo's stat blocks (Stephen,
    /// 2026-12-06). A row under another keeps the body's size, as the Add rows beside it do.
    static func font(indent: CGFloat) -> Font {
        .custom(FontName.condensedBold, size: indent > 0 ? TerminalRow.bodySize : 15, relativeTo: .body)
    }

    /// An indented row's face. A banner is the same one whether it's selected or not: the kit's selected banner has
    /// gold and red edges of its own, which would make three lines with `SelectedStripEdge`.
    private var slot: SkinSlot {
        switch (look, isSelected) {
        case (.banner, _): .bannerRow
        case (_, true): .rowSelected
        case (_, false): .row
        }
    }
}

/// Starship's type: the monospaced letters of a Starfinder card's terminal plate (tabletop-kit's `TerminalPlate`),
/// in the planner's case. Other skins keep the system's.
private struct TerminalType: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .starship {
            content.fontDesign(.monospaced).fontWeight(.semibold)
        } else {
            content
        }
    }
}

private struct PlannerListTitle: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            content.font(.headline).textCase(nil).skinInk(on: .background)
        }
    }
}

private struct PlannerAddRow: ViewModifier {
    let indent: CGFloat
    @Environment(\.skin) private var skin
    @Environment(\.plannerRowGround) private var ground

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content.padding(.leading, indent).foregroundStyle(.secondary)
        } else {
            content
                .buttonStyle(.borderless)
                .padding(.leading, indent + skin.rowRoom)
                .skinInk(.accent) { $0.foregroundStyle(.secondary) }
                .skinInk(on: .background)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
    }
}

private struct GameHeader: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            content.font(.subheadline.bold()).textCase(nil)
                .modifier(TerminalType())
                .padding(.vertical, 6).padding(.horizontal, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .skinFace(.listHeader) { $0 }
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 2, trailing: 12))
        }
    }
}

/// A campaign's name in the Campaigns column. Painted in Pathfinder, it is set in the spirit of the Taroca of Paizo's
/// trade dress: Cinzel Bold's inscriptional capitals and small capitals, in gold with open tracking (Stephen,
/// 2026-12-07). Cinzel is Turnkeeper's own, in `Resources/Fonts`; without it the system's font stands in.
struct CampaignName: View {
    /// The Player Core's gold, as the kit's Parchment ink (tabletop-kit#153).
    static let gold = Color(red: 0xDD / 255, green: 0xBC / 255, blue: 0x75 / 255)
    /// Cinzel's PostScript name: a variable font, set bold by weight.
    static let font = "Cinzel-Regular"

    let name: String
    @Environment(\.skin) private var skin

    var body: some View {
        if skin.id == .parchment {
            Text(name)
                .font(.custom(Self.font, size: 16, relativeTo: .body))
                .fontWeight(.bold)
                .tracking(0.8)
                .foregroundStyle(Self.gold)
                .modifier(TightLines())
        } else {
            PlannerName(name)
        }
    }
}

/// A display face's own leading is wide: two lines of a name sit closer, where the system can set it.
private struct TightLines: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.lineHeight(.multiple(factor: 0.9))
        } else {
            content
        }
    }
}
