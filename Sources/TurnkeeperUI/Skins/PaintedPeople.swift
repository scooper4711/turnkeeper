import PaintedSkins
import SwiftUI

// What People's sheets, the table-sharing sheets and the board's popovers add to the painted pages' helpers (#336,
// R11.7). The guide is in `PaintedDetail.swift`. Flat, each returns what it was given.

extension View {
    /// A control the system tints, in the face's accent and the painted rows' type: a menu `Picker` in a form's row,
    /// whose choice then reads as a painted menu's with the system's chevron, a `Toggle`'s switch, a row's button.
    /// Give a picker or a toggle a label of `Text(…).paintedLabel()`. Flat, as it is.
    func paintedAccentControl() -> some View {
        modifier(PaintedAccentControl())
    }
}

private struct PaintedAccentControl: ViewModifier {
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    func body(content: Content) -> some View {
        if skin != nil, let ink {
            content.font(PaintedType.label).tint(ink.accent.color)
        } else {
            content
        }
    }
}

/// Hands its content the skin of the painted form it is in, as `@PageSkin` reads it: for a text field's prompt
/// (`paintedPrompt(on:)`) written in a view that is outside the form, such as the one that paints it.
struct PageSkinField<Content: View>: View {
    @ViewBuilder let content: (Skin?) -> Content
    @PageSkin private var skin

    var body: some View {
        content(skin)
    }
}

/// A list of sections that a painted sheet draws as a grouped form, whose sections the skin can put on faces; a
/// `List` lays them out alike on iOS. Flat, the `List` itself.
struct PaintedList<Content: View>: View {
    @ViewBuilder let content: Content
    @PageSkin private var skin

    var body: some View {
        if skin == nil {
            List { content }
        } else {
            Form { content }.formStyle(.grouped)
        }
    }
}

/// A choice among a few in a form row, titled: a segmented `Picker`, or painted, its title in the accent beside a
/// row of chips (`paintedChoice`). The chips name themselves, so VoiceOver reads each with its title.
struct PaintedChoiceRow<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [PaintedOption<Value>]
    @PageSkin private var skin

    var body: some View {
        if skin == nil {
            picker
        } else {
            LabeledContent {
                picker.paintedChoice($selection, options: options)
            } label: {
                Text(title).paintedLabel()
            }
        }
    }

    private var picker: some View {
        Picker(title, selection: $selection) {
            ForEach(options) { Text($0.title).tag($0.value) }
        }
        .pickerStyle(.segmented)
    }
}
