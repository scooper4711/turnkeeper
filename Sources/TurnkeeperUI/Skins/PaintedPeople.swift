import PaintedSkins
import SwiftUI

// What People's sheets, the table-sharing sheets and the board's popovers add to the painted pages' helpers (#336,
// R11.7). The guide is in `PaintedDetail.swift`. Flat, each returns what it was given.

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
