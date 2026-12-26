import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// A subsystem card's picture: one of the scenario's handouts, or a new one made from a pasted or chosen image, named
/// after the card. A picture is a handout so that it syncs, travels in exports and reaches the players like one.
struct CardPictureSection: View {
    let scenarioID: UUID
    let cardName: String
    @Binding var handoutID: UUID?
    /// The handouts this editing made, for the editor to remove on Cancel or once replaced.
    @Binding var created: [UUID]
    @Environment(AppModel.self) private var model
    @State private var isChoosingFile = false

    private var pictures: [Handout] { model.library.handouts(in: scenarioID).filter(\.hasImage) }

    var body: some View {
        PaintedSection {
            if let path = handoutID.flatMap(model.picturePath) {
                // The picture keeps its own colors on a painted face.
                HandoutImage(path: path).frame(height: 160)
                Button("Remove Picture", systemImage: "xmark.circle", role: .destructive) { handoutID = nil }
                    .paintedButton(.destructive)
            }
            Menu {
                ForEach(pictures) { handout in
                    Button(handout.name) { handoutID = handout.id }
                }
            } label: {
                PaintedMenuTitle("Use a Handout…")
            }
            .paintedMenu()
            .disabled(pictures.isEmpty)
            HStack(spacing: 12) {
                PasteButton(supportedContentTypes: ArtworkPasteboard.pasteTypes) { providers in
                    Task { await paste(providers) }
                }
                .labelStyle(.titleAndIcon)
                Button("Choose Image…", systemImage: "folder") { isChoosingFile = true }
            }
            .buttonStyle(.bordered)
            .paintedAccent(font: .system)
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

    /// The pasted image, read first: an unusable clipboard makes no handout.
    private func paste(_ providers: [NSItemProvider]) async {
        guard let image = await ArtworkPasteboard.imageData(from: providers) else {
            model.errorMessage = ArtworkPasteboard.unusableMessage(for: providers)
            return
        }
        await use(image)
    }

    /// A new handout holding the image becomes the card's picture.
    private func use(_ image: Data) async {
        guard let id = await model.addPictureHandout(named: cardName, image: image, in: scenarioID) else { return }
        handoutID = id
        created.append(id)
    }

    private func choose(_ url: URL) async {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        await use(data)
    }
}
