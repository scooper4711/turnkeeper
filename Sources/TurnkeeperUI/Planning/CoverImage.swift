import SwiftUI
import TurnkeeperKit

/// A scenario's cover, from this device's cache, downloaded on first display (R12.4). Without one, or while it
/// loads, the map symbol a scenario has always had.
struct CoverImage: View {
    let url: URL?
    let height: CGFloat
    /// Whether the map symbol takes the cover's height, so the view doesn't grow when the cover arrives. Off in the
    /// planner's rows, whose symbol stays as a Label always drew it.
    var holdsHeight = true
    @Environment(AppModel.self) private var model
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: displayScale)
                    .resizable()
                    .scaledToFit()
                    // Whole and square: Paizo's Community Use Policy forbids cropping, rounded corners included.
                    // On a painted page the cover keeps its colors, in the skin's frame (R11.7).
                    .paintedFrame()
                    .frame(height: height)
            } else {
                Image(systemName: "map")
                    .frame(height: holdsHeight ? height : nil)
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
