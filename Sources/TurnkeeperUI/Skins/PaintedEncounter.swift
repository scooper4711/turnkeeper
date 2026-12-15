import PaintedSkins
import SwiftUI

// What the encounter editor and its Add sheets add to the painted pages' helpers (#336, R11.7): a picker as an
// accent menu, the face's accent for the system's own controls, a list's rows on plates and art in the skin's
// portrait. The guide is in `PaintedDetail.swift`. Flat, each returns what it was given.

extension View {
    /// A menu `Picker` in a form row as a labeled accent menu with a chevron, as `FactionMenu` is: `title` names the
    /// menu for VoiceOver, with the option picked as its value. Flat, the picker itself.
    func paintedMenuPicker<Value: Hashable>(_ title: String, selection: Binding<Value>,
                                            options: [PaintedOption<Value>]) -> some View {
        PaintedMenuPicker(title: title, selection: selection, options: options, flat: self)
    }

    /// The system's own controls in a row, such as a stepper, a switch or an icon button, in the face's accent:
    /// the system's blue doesn't read on every face. Flat, as it is.
    func paintedTint() -> some View {
        modifier(PaintedTint())
    }

    /// A row of a painted sheet's `List` on the skin's row plate (stone in Parchment, a hexagon in Starship), with
    /// the plate's ink. Flat, as it is.
    func paintedListRow() -> some View {
        modifier(PaintedListRow())
    }

    /// A form's one-line text field without `fieldLabel`, in the skin's well: on the Mac, where the form labels the
    /// field itself, beside its title in the face's accent, so that the well goes around the field alone. Flat, as
    /// it is.
    func paintedFormField(_ title: String) -> some View {
        modifier(PaintedFormField(title: title))
    }

    /// A creature's art in the skin's portrait frame: round in Parchment, a hexagon in Starship. Flat, as it is.
    func paintedPortrait() -> some View {
        modifier(PaintedPortrait())
    }
}

private struct PaintedMenuPicker<Value: Hashable, Flat: View>: View {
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
                Menu {
                    Picker(title, selection: $selection) {
                        ForEach(options) { Text($0.title).tag($0.value) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    HStack(spacing: 4) {
                        Text(picked)
                        MenuChevron()
                    }
                }
                .paintedMenu()
                .fixedSize()
                .accessibilityLabel(title)
                .accessibilityValue(picked)
            } label: {
                Text(title).paintedLabel()
            }
        }
    }

    private var picked: String {
        options.first { $0.value == selection }?.title ?? ""
    }
}

private struct PaintedFormField: ViewModifier {
    let title: String
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            #if os(macOS)
            LabeledContent {
                content.labelsHidden().paintedField()
            } label: {
                Text(title).paintedLabel()
            }
            #else
            content.paintedField()
            #endif
        }
    }
}

private struct PaintedTint: ViewModifier {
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

private struct PaintedListRow: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.skinListRow(.waiting) { $0 }
        }
    }
}

private struct PaintedPortrait: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.skinPortrait { $0 }
        }
    }
}
