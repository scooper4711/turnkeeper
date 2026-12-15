import ArtPieces
import PaintedSkins
import SwiftUI
import TurnkeeperKit

// The parts Report to Paizo and the kept form add to the painted pages (#336, R11.7): a toggle as a chip, a bar along
// a sheet's bottom, and a name heading its row. The guide is in `PaintedDetail.swift`. Flat, each returns what it
// was given.

extension View {
    /// A toggle shown as a button, as a chip of the skin lit while it is on, as the mock-ups draw Reporting A to D and
    /// a player's Slow track, Replay and Died. VoiceOver and UI tests get the system's toggle, with its value. Put it
    /// on the `Toggle` itself, inside Flat's `.toggleStyle(.button)`, so the nearer style wins painted.
    func paintedToggleChip() -> some View {
        modifier(PaintedToggleChip())
    }

    /// A bar of buttons along a sheet's bottom in the skin's bar, with Starship's cyan line along its top edge. Put
    /// the bar's padding before it. Flat, `flat`.
    func paintedBottomBar<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        PaintedBottomBar(content: self, flat: flat(self))
    }

    /// Paints a sheet's root as `paintedSheet()` does, or, presented on the whole screen, as `paintedPage()`: a full
    /// screen cover gets no presentation background, which may keep the sheets presented over it from showing over
    /// it (see the report in #336).
    @ViewBuilder
    func paintedSheet(isFullScreen: Bool) -> some View {
        if isFullScreen { paintedPage() } else { paintedSheet() }
    }

    /// A name heading its row on a face, such as a player's in Report to Paizo: the face's full ink in the painted
    /// headers' type. Flat, as it is.
    func paintedName() -> some View {
        modifier(PaintedName())
    }
}

private struct PaintedName: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.font(PaintedType.header).paintedValue()
        }
    }
}

private struct PaintedToggleChip: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.toggleStyle(ChipToggleStyle())
        }
    }
}

/// A toggle as a chip, lit while it is on. A button made inside the style, as the kit's `SkinToggleStyle` is, with
/// the system's toggle for VoiceOver and UI tests.
private struct ChipToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: { configuration.label }
            .buttonStyle(ChipToggleButtonStyle(isOn: configuration.isOn))
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.button)
            }
    }
}

private struct ChipToggleButtonStyle: ButtonStyle {
    let isOn: Bool

    func makeBody(configuration: Configuration) -> some View {
        ChipToggleLabel(configuration: configuration, isOn: isOn)
    }
}

private struct ChipToggleLabel: View {
    let configuration: ButtonStyleConfiguration
    let isOn: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .paintedChip(selected: isOn)
            .brightness(configuration.isPressed ? -0.12 : 0)
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Rectangle())
    }
}

private struct PaintedBottomBar<Content: View, Flat: View>: View {
    let content: Content
    let flat: Flat
    @PageSkin private var skin

    var body: some View {
        if let skin, skin.face(.bar) != nil {
            content
                .skinBar { $0 }
                .overlay(alignment: .top) { line(of: skin) }
        } else {
            flat
        }
    }

    @ViewBuilder private func line(of skin: Skin) -> some View {
        if let line = skin.palette?.line {
            HexColor(line).color.frame(height: 2).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
