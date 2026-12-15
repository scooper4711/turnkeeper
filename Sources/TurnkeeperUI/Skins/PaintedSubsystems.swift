import PaintedSkins
import SwiftUI

// What the subsystem editors, their target sheets and the board's sheets add to the painted pages' helpers (#336,
// R11.7): a switch with its label in the accent, a labeled row of chips, a menu's title with its
// chevron. The guide is in `PaintedDetail.swift`. Flat, each shows what it was given.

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
            .paintedAccent(font: .system)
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
        painted({ $0.paintedButton(kind) }, flat: flat)
    }

    /// A button as a chip of the skin as wide as its cell, such as a condition to add. Flat, as `flat` styles it.
    func paintedChipButton<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        painted({ $0.buttonStyle(WideChipStyle()) }, flat: flat)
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

extension View {
    /// A pad's action button, such as Temp HP, on the skin's plate while it can be used. Disabled, the kit's plate
    /// fades to half, which leaves its ink unreadable on Starship's cyan; so a disabled one is drawn as an outline in
    /// the ground's quiet ink, which reads at 4.5 to 1. Flat, as `flat` styles it.
    func paintedActionButton<Flat: View>(_ kind: PaintedButtonKind, @ViewBuilder flat: (Self) -> Flat) -> some View {
        PaintedActionButton(kind: kind, content: self, flat: flat(self))
    }
}

private struct PaintedActionButton<Content: View, Flat: View>: View {
    let kind: PaintedButtonKind
    let content: Content
    let flat: Flat
    @PageSkin private var skin
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        if skin == nil {
            flat
        } else if isEnabled {
            content.paintedButton(kind)
        } else {
            content.buttonStyle(UnavailablePlateStyle())
        }
    }
}

/// A button that can't be used now: its label in the ground's quiet ink inside an outline of the same ink, at full
/// strength, where a plate would be.
private struct UnavailablePlateStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        UnavailablePlate(label: configuration.label)
    }
}

private struct UnavailablePlate<Label: View>: View {
    let label: Label
    @Environment(\.skinInk) private var ink

    var body: some View {
        let color = ink?.secondary.color ?? .secondary
        label
            .foregroundStyle(color)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(color, lineWidth: 1.5) }
    }
}
