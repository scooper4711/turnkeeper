import Foundation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Where a copied picture goes. The app's is the system clipboard; the demo's keeps it in memory, since the Macs
/// that run the UI tests have no clipboard without someone logged in.
protocol ImagePasteboard: AnyObject {
    func copy(png: Data)
}

final class SystemImagePasteboard: ImagePasteboard {
    func copy(png: Data) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(png, forType: .png)
        #else
        UIPasteboard.general.setData(png, forPasteboardType: "public.png")
        #endif
    }
}

final class InMemoryImagePasteboard: ImagePasteboard {
    private(set) var png: Data?

    func copy(png: Data) {
        self.png = png
        #if DEBUG
        // For looking at the picture: the temporary folder of the demo's app, or its simulator's container.
        try? png.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("player-screen.png"))
        #endif
    }
}
