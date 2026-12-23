import PaintedSkins
import TurnkeeperKit
import SwiftUI
import UniformTypeIdentifiers

/// A handout in the planner: its name and image, with Paste, Choose Image… and Show Players. Painted in the
/// campaign's skin (R11.7): the name and buttons on a panel, the image in its own colors in a frame.
struct HandoutView: View {
    let handout: Handout
    @Environment(AppModel.self) private var model
    @State private var isChoosingFile = false
    @State private var isPresentingHere = false

    var body: some View {
        VStack(spacing: 16) {
            HandoutHeader(name: nameBinding) { controls }
            if handout.hasImage {
                HandoutImage(path: handout.imagePath)
            } else {
                ContentUnavailableView("No Image", systemImage: "photo", description: Text(
                    "Paste an image or PDF page copied from Pluck or a PDF viewer, choose a file, or drop one here."))
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        #if os(macOS)
        .onPasteCommand(of: ArtworkPasteboard.pasteTypes) { model.setImage(from: $0, forHandout: handout.id) }
        #endif
        .onDrop(of: ArtworkPasteboard.acceptedTypes, isTargeted: nil) { providers in
            model.setImage(from: providers, forHandout: handout.id)
            return true
        }
        // Before the importer and the players' view, which keep the system's look.
        .paintedPage()
        .navigationTitle(handout.name)
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.image, .pdf]) { result in
            guard case .success(let url) = result else { return }
            Task { await choose(url) }
        }
        .playerPresentation(isPresented: $isPresentingHere) {
            HandoutPlayerView(name: handout.name, imagePath: handout.imagePath)
        }
    }

    /// In the page rather than the toolbar: iOS ignores a paste button it can't see in full.
    private var controls: some View {
        // Show Players goes on a line of its own where the three don't fit in a row, as on an iPhone.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                imageButtons
                Spacer()
                showPlayersButton
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) { imageButtons }
                showPlayersButton
            }
        }
        .buttonStyle(.bordered)
    }

    @ViewBuilder
    private var imageButtons: some View {
        // The system's own control, left as it draws it: iOS ignores a paste button it can't see in full.
        PasteButton(supportedContentTypes: ArtworkPasteboard.pasteTypes) {
            model.setImage(from: $0, forHandout: handout.id)
        }
        .labelStyle(.titleAndIcon)
        Button("Choose Image…", systemImage: "folder") { isChoosingFile = true }
            .paintedButton()
    }

    private var showPlayersButton: some View {
        Button("Show Players", systemImage: "eye") {
            PlayerDisplay.shared.show(handout: handout)
            if !PlayerDisplay.shared.hasSecondScreen { isPresentingHere = true }
        }
        // Before the Flat style: the one nearer the button wins.
        .paintedButton(.primary)
        .buttonStyle(.borderedProminent)
        .disabled(!handout.hasImage)
    }

    private var nameBinding: Binding<String> {
        Binding(get: { handout.name }, set: { name in
            var edited = handout
            edited.name = name
            model.library.save(edited)
        })
    }

    private func choose(_ url: URL) async {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        await model.setImage(data, forHandout: handout.id)
    }
}

/// A handout's name and its buttons: on a panel of the skin when the page is painted, as they were in Flat.
private struct HandoutHeader<Controls: View>: View {
    @Binding var name: String
    @ViewBuilder let controls: Controls
    @PageSkin private var skin

    var body: some View {
        VStack(spacing: 16) {
            nameField
            controls
        }
        .paintedPanel()
    }

    @ViewBuilder private var nameField: some View {
        let field = TextField("Name", text: $name, prompt: skin.map { Text("Name").paintedPrompt(on: $0) })
            .titleEntry()
            .font(.title2)
        if skin == nil {
            field.textFieldStyle(.roundedBorder)
        } else {
            field.textFieldStyle(.plain).padding(.vertical, 4).paintedField()
        }
    }
}

/// A handout image, as large as fits.
struct HandoutImage: View {
    let path: String
    @Environment(AppModel.self) private var model
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                // On a painted page, the picture keeps its colors in the skin's frame (R11.7).
                Image(decorative: image, scale: 1).resizable().scaledToFit().paintedFrame()
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: "\(path) \(model.fileArrivals)") {
            guard let url = model.artURL(for: path) else { return }
            image = await ArtLoader.shared.image(at: url, maxPixels: 0)
        }
    }
}

/// What the players see for a handout: the image on black, with its name as a caption. Tap to close.
struct HandoutPlayerView: View {
    let name: String
    let imagePath: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 12) {
                HandoutImage(path: imagePath)
                Text(name).font(.title2.weight(.semibold)).foregroundStyle(.white)
            }
            .padding()
        }
        .onTapGesture { dismiss() }
        #if os(iOS)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        #else
        .frame(minWidth: 640, idealWidth: 900, minHeight: 640, idealHeight: 900)
        #endif
    }
}
