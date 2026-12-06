import Bestiary
import PaintedSkins
import SwiftUI

// How the planner wears the skins (#223, R11.7). The Campaigns column lies on a neutral ground, each game's campaigns
// in their own game's skin; the columns to its right take the selected campaign's. Flat is the system's own drawing.
// Modeled on Chronicle Keeper's `Skins.swift`: a third app with these helpers moves them to the kit.

extension View {
    /// Small, secondary text: the face's own quiet ink, as half of a painted ink isn't readable.
    func quiet() -> some View {
        skinInk(.secondary) { $0.foregroundStyle(.secondary) }
    }

    /// The skin's background behind a column, and its bar over it.
    func skinnedPage() -> some View {
        modifier(SkinnedPage())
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

private struct SkinnedPage: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content
        } else {
            content
                .scrollContentBackground(.hidden)
                .background { SkinBackground { Color.clear }.ignoresSafeArea() }
                // The bar stays clear over the background: a filled one covers the iPad's large title. The Mac's
                // window has one toolbar over all three columns, and the Campaigns column is neutral, so it isn't
                // painted there either.
                #if os(iOS)
                .listStyle(.plain)
                .toolbarColorScheme(.dark, for: .navigationBar)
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
                .environment(\.colorScheme, .dark)
                #if os(iOS)
                // The plate shows the selection; the iPad's focused list would fill the row around it in the tint.
                // The toolbar is attached outside, so its buttons keep theirs.
                .tint(.clear)
                .listStyle(.plain)
                .toolbarBackground(Self.ground, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
                #endif
        }
    }
}

private struct PlannerRow: ViewModifier {
    let isSelected: Bool
    let look: SkinRowLook
    let indent: CGFloat
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .flat {
            content.padding(.leading, indent)
        } else {
            content
                .padding(.vertical, 6)
                .padding(.horizontal, skin.rowRoom)
                .listRowInsets(EdgeInsets(top: 3, leading: 12 + indent, bottom: 3, trailing: 12))
                .skinListRow(isSelected ? .selected : .waiting, look: look) { $0 }
                .listRowSeparator(.hidden)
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
                .padding(.vertical, 6).padding(.horizontal, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .skinFace(.listHeader) { $0 }
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 2, trailing: 12))
        }
    }
}
