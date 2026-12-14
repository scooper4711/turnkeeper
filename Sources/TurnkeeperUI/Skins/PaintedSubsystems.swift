import ArtPieces
import PaintedSkins
import SwiftUI

// What the subsystem editors, their target sheets and the board's sheets add to the painted pages' helpers (#336,
// R11.7): a switch with its label in the accent, a labeled row of chips, a warning in ink that reads on a face, a
// menu's title with its chevron. The guide is in `PaintedDetail.swift`. Flat, each shows what it was given.

/// A switch in a form row, its label in the face's accent and the switch in its tint. VoiceOver and UI tests find
/// it by its title, as before. Flat, `Toggle(title, isOn:)`.
struct PaintedToggle: View {
    let title: String
    @Binding var isOn: Bool

    init(_ title: String, isOn: Binding<Bool>) {
        self.title = title
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) { Text(title).paintedLabel() }
            .paintedTint()
    }
}

/// A menu's label: its title, and painted, the chevron that says it opens, which VoiceOver doesn't read. Use it
/// with `.paintedMenu()` on the `Menu`. Flat, the title alone, filling the row as before.
struct PaintedMenuTitle: View {
    let title: String
    @PageSkin private var skin

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        if skin == nil {
            Text(title).fillingRow()
        } else {
            HStack(spacing: 4) {
                Text(title)
                MenuChevron().accessibilityHidden(true)
            }
            .fillingRow()
        }
    }
}

extension View {
    /// A segmented `Picker` in a form row as chips beside its title in the face's accent, as a labeled row:
    /// `Picker(…).pickerStyle(.segmented).paintedLabeledChoice("Kind", $kind, options: […])`. Flat, the picker.
    func paintedLabeledChoice<Value: Hashable>(_ title: String, _ selection: Binding<Value>,
                                               options: [PaintedOption<Value>]) -> some View {
        PaintedLabeledChoice(title: title, selection: selection, options: options, flat: self)
    }

    /// A warning among a section's rows, such as a `Label` with a triangle: the system's orange doesn't read on
    /// parchment, so painted it takes the skin's danger ink, which does. Flat, in orange as before.
    func paintedWarning() -> some View {
        modifier(PaintedWarning())
    }
}

private struct PaintedLabeledChoice<Value: Hashable, Flat: View>: View {
    let title: String
    @Binding var selection: Value
    let options: [PaintedOption<Value>]
    let flat: Flat
    @PageSkin private var skin

    var body: some View {
        if skin == nil {
            flat
        } else {
            LabeledContent {
                flat.paintedChoice($selection, options: options)
            } label: {
                Text(title).paintedLabel()
            }
        }
    }
}

private struct PaintedWarning: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            content.foregroundStyle(HexColor(palette.danger).color)
        } else {
            content.foregroundStyle(.orange)
        }
    }
}
