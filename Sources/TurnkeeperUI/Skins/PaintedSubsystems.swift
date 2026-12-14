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

/// Hands a row the skin of the painted page or sheet it is on, for what only takes a skin, such as a text field's
/// prompt: `WithPageSkin { skin in TextField("Name", text: $name, prompt: Text("Ezren").paintedPrompt(on: skin)) }`.
/// For a view that calls `paintedSheet()` itself, whose own `@PageSkin` is outside the sheet and reads nil.
struct WithPageSkin<Content: View>: View {
    @ViewBuilder let content: (Skin?) -> Content
    @PageSkin private var skin

    var body: some View {
        content(skin)
    }
}

/// A menu `Picker` without a title of its own, such as one at the start of a row, as the accent text of what is
/// picked with a chevron. `title` names it for VoiceOver. Flat, the picker itself.
struct PaintedInlineMenuPicker<Value: Hashable, Flat: View>: View {
    let title: String
    @Binding var selection: Value
    let options: [PaintedOption<Value>]
    let flat: Flat
    @PageSkin private var skin

    var body: some View {
        if skin == nil {
            flat
        } else {
            Menu {
                Picker(title, selection: $selection) {
                    ForEach(options) { Text($0.title).tag($0.value) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                HStack(spacing: 4) {
                    Text(picked)
                    MenuChevron().accessibilityHidden(true)
                }
            }
            .paintedMenu()
            .fixedSize()
            .accessibilityLabel(title)
            .accessibilityValue(picked)
        }
    }

    private var picked: String {
        options.first { $0.value == selection }?.title ?? ""
    }
}

extension View {
    /// A button that Flat styles itself, such as a bordered pad key, on the skin's plate when painted: a style set
    /// closer to the button wins, so Flat's can't be under the plate's. `.paintedButton(.primary) { $0.tint(.blue) }`.
    func paintedButton<Flat: View>(_ kind: PaintedButtonKind, @ViewBuilder flat: (Self) -> Flat) -> some View {
        PaintedOrFlat(painted: paintedButton(kind), flat: flat(self))
    }

    /// A button as a chip of the skin as wide as its cell, such as a condition to add. Flat, as `flat` styles it.
    func paintedChipButton<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        PaintedOrFlat(painted: buttonStyle(WideChipStyle()), flat: flat(self))
    }

    /// Text or a page that isn't a form, such as a rules page, on a section's face with room around it. Flat, as it
    /// is.
    func paintedPanel() -> some View {
        modifier(PaintedPanel())
    }
}

/// One view painted, another in Flat.
private struct PaintedOrFlat<Painted: View, Flat: View>: View {
    let painted: Painted
    let flat: Flat
    @PageSkin private var skin

    var body: some View {
        if skin == nil { flat } else { painted }
    }
}

private struct WideChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        WideChipLabel(configuration: configuration)
    }
}

private struct WideChipLabel: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .paintedChip()
            .brightness(configuration.isPressed ? -0.12 : 0)
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Rectangle())
    }
}

private struct PaintedPanel: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin?.face(.section) == nil {
            content
        } else {
            content.padding(20).skinFace(.section) { $0 }.padding(16)
        }
    }
}
