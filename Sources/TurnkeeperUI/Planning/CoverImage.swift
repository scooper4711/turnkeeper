import SwiftUI
import TurnkeeperKit

/// A scenario's cover, from this device's cache, downloaded on first display (R12.4). Without one, or while it
/// loads, the map symbol a scenario has always had.
struct CoverImage: View {
    let url: URL?
    let height: CGFloat
    @Environment(AppModel.self) private var model
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: displayScale)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .frame(height: height)
            } else {
                // Drawn as a Label's symbol always was, so a row without a cover looks as it did.
                Image(systemName: "map")
            }
        }
        .accessibilityHidden(true)
        .task(id: url) { image = await load() }
    }

    private func load() async -> CGImage? {
        guard let url, let file = await model.covers.file(for: url) else { return nil }
        return await ArtLoader.shared.image(at: file, maxPixels: Int(height * 2 * displayScale))
    }
}
