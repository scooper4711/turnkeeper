import CharacterImport
import SwiftUI

/// Picks an iconic pregen, each with its portrait, name and class: a Table Buddy for a party or a session's Who's
/// here?, or the iconic a person plays as their character, with the level the GM picks first (R14.27.3).
struct TableBuddyPicker: View {
    let choices: [PregenCatalog.Character]
    var title = "Add Table Buddy"
    /// The level the person plays at, for an iconic; nil for a Table Buddy, whose level the Guide gives.
    var level: Binding<Int>?
    /// The level a Table Buddy is wanted at, when it is known: a row tells when its pregen has no sheet there.
    var tableBuddyLevel: Int?
    let add: (String) async -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let level {
                    Section {
                        LevelMenuRow(level: level)
                            .accessibilityIdentifier("iconicLevel")
                    } footer: {
                        Text("The sheet is the iconic's at this level, or the nearest level below it comes at.")
                    }
                }
                ForEach(choices) { pregen in row(pregen) }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .sheetFrame(minWidth: 360, minHeight: 480)
    }

    private func row(_ pregen: PregenCatalog.Character) -> some View {
        Button {
            Task { await add(pregen.key) }
            dismiss()
        } label: {
            HStack(spacing: 12) {
                TableBuddyPortrait(url: model.pregenArtURL(pregen.key))
                VStack(alignment: .leading) {
                    Text(pregen.name).font(.headline)
                    Text(pregen.className).foregroundStyle(.secondary)
                    if let note = sheetNote(pregen) {
                        Text(note).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            // The whole row answers a tap, not just its portrait and name.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// "No level 7 sheet: plays at level 5", when the pregen has no sheet at the level picked or wanted.
    private func sheetNote(_ pregen: PregenCatalog.Character) -> String? {
        guard let wanted = level?.wrappedValue ?? tableBuddyLevel else { return nil }
        return model.pregenSheetNote(pregen.key, wanted: wanted)
    }
}

/// A pregen's Community Use portrait, or a person symbol when there's none.
private struct TableBuddyPortrait: View {
    let url: URL?

    var body: some View {
        Group {
            if let url, let image = CGImageSource.firstImage(at: url) {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
            } else {
                Image(systemName: "person.crop.square").font(.title).foregroundStyle(.secondary)
            }
        }
        .frame(width: 44, height: 56)
    }
}

private extension CGImageSource {
    /// A small thumbnail of the image at a URL, for a list row.
    static func firstImage(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 168]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
