import TurnkeeperKit
import SwiftUI

/// A subsystem card's picture: one of the scenario's handouts, or a new one made from a pasted or chosen image, named
/// after the card. A picture is a handout so that it syncs, travels in exports and reaches the players like one.
struct CardPictureSection: View {
    let scenarioID: UUID
    let cardName: String
    @Binding var handoutID: UUID?
    @Environment(AppModel.self) private var model
    @State private var isChoosingFile = false

    private var pictures: [Handout] { model.library.handouts(in: scenarioID).filter(\.hasImage) }

    var body: some View {
        Section {
            if let path = handoutID.flatMap(model.picturePath) {
                HandoutImage(path: path).frame(height: 160)
                Button("Remove Picture", systemImage: "xmark.circle", role: .destructive) { handoutID = nil }
            }
            Menu {
                ForEach(pictures) { handout in
                    Button(handout.name) { handoutID = handout.id }
                }
            } label: {
                Text("Use a Handout…").fillingRow()
            }
            .disabled(pictures.isEmpty)
            HStack(spacing: 12) {
                PasteButton(supportedContentTypes: ArtworkPasteboard.pasteTypes) { providers in
                    model.setImage(from: providers, forHandout: newHandout())
                }
                .labelStyle(.titleAndIcon)
                Button("Choose Image…", systemImage: "folder") { isChoosingFile = true }
            }
            .buttonStyle(.bordered)
        } header: {
            Text("Picture")
        } footer: {
            Text("Shown on the card and, large, on the player screen. A new picture becomes a handout of the "
                + "scenario named after the card.")
        }
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.image, .pdf]) { result in
            guard case .success(let url) = result else { return }
            Task { await choose(url) }
        }
    }

    /// A handout for a new picture, named after the card, which becomes the card's picture.
    private func newHandout() -> UUID {
        let name = cardName.trimmingCharacters(in: .whitespaces)
        let handout = Handout(scenarioID: scenarioID, name: name.isEmpty ? "Picture" : name)
        model.library.save(handout)
        handoutID = handout.id
        return handout.id
    }

    private func choose(_ url: URL) async {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        await model.setImage(data, forHandout: newHandout())
    }
}
