import ArtPieces
import PaintedSkins
import SwiftUI
import TurnkeeperKit

// More parts for the painted pages and sheets of the planner (#336, R11.7): a picture's frame, a panel for a page
// that isn't a form, a picker in the accent, and a choice between two drawings. The guide is in `PaintedDetail.swift`.
// Flat, each returns what it was given.

extension View {
    /// A picture's frame: gold in Parchment, cyan in Starship. The picture itself keeps its own colors, and the frame
    /// takes no room. Flat, as it is.
    func paintedFrame() -> some View {
        modifier(PaintedFrame())
    }

    /// A panel of the page's section face around a group of views, for a painted page that isn't a form, with the room
    /// its edge needs. Flat, as it is.
    func paintedPanel() -> some View {
        modifier(PaintedPanel())
    }

    /// A menu `Picker` in a form's row, its choice in the face's accent with the system's chevron. Give it a label of
    /// `Text(…).paintedLabel()`. Flat, as it is.
    func paintedPicker() -> some View {
        modifier(PaintedPicker())
    }

    /// A warning on a section's face, such as why an import failed, in the skin's red that reads there. Put it before
    /// Flat's own color: the one nearer the view wins. Flat, as it is.
    func paintedWarning() -> some View {
        modifier(PaintedWarning())
    }

    /// One drawing on a painted page or sheet, another in Flat, where the two differ by more than a modifier:
    /// `.painted { $0.paintedChip() } flat: { $0.padding(4).background(.tint, in: Capsule()) }`.
    func painted<Painted: View, Flat: View>(@ViewBuilder _ painted: (Self) -> Painted,
                                            @ViewBuilder flat: (Self) -> Flat) -> some View {
        PaintedEither(painted: painted(self), flat: flat(self))
    }
}

/// Room on painted pages.
enum PaintedSpacing {
    /// Between a field and the control beside it in a row. The field's well reaches past the field and takes no
    /// room (`paintedField()`), so a row's usual spacing would let the well touch, or cover, the control's words.
    static let besideWell: CGFloat = 16
}

/// Hands its content the skin of the painted page it is on, as `@PageSkin` reads it: for a text field's prompt
/// (`paintedPrompt(on:)`) written in a view that is outside the painted form, such as the one that paints it.
struct PageSkinReader<Content: View>: View {
    @ViewBuilder let content: (Skin?) -> Content
    @PageSkin private var skin

    var body: some View {
        content(skin)
    }
}

private struct PaintedFrame: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let skin, let ground = skin.face(.background) {
            // Starship's frames are its line's cyan; Parchment's the gold of its headers.
            let color = skin.palette?.line.map { HexColor($0).color } ?? ground.ink.accent.color
            content.padding(2).overlay { Rectangle().strokeBorder(color, lineWidth: 2) }.padding(-2)
        } else {
            content
        }
    }
}

private struct PaintedPanel: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.skinEdgePadding(.section).skinEdge(.section) { $0 }
        }
    }
}

private struct PaintedPicker: ViewModifier {
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    func body(content: Content) -> some View {
        if skin != nil, let ink {
            content.tint(ink.accent.color)
        } else {
            content
        }
    }
}

private struct PaintedWarning: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            content.foregroundStyle(HexColor(palette.danger).color)
        } else {
            content
        }
    }
}

private struct PaintedEither<Painted: View, Flat: View>: View {
    let painted: Painted
    let flat: Flat
    @PageSkin private var skin

    var body: some View {
        if skin == nil { flat } else { painted }
    }
}
