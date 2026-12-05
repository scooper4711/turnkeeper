import CoreGraphics
import Foundation
import TurnkeeperKit

/// A stand-in cover for the demo's scenario (`--demo-cover`), drawn here and put into the cover cache, so the demo
/// and the UI tests show a scenario with a cover without downloading one.
enum DemoCover {
    static var isWanted: Bool { ProcessInfo.processInfo.arguments.contains("--demo-cover") }

    /// The address the cover is kept under: on a server covers may come from, and never asked of it.
    private static let address = URL(string: "https://paizo.com/turnkeeper-demo/cover.png")

    /// Gives each of the model's scenarios the cover.
    @MainActor
    static func add(to model: AppModel) {
        guard let address, let image = picture(), let file = ImageFile.png(image),
              (try? model.covers.keep(file, for: address)) != nil else { return }
        for var scenario in model.library.scenarios {
            scenario.coverURL = address
            model.library.save(scenario)
        }
    }

    /// A book's cover in the usual upright shape: a dark board, a band for the title, and the demo's figure.
    static func picture() -> CGImage? {
        let size = CGSize(width: 600, height: 800)
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(CGColor(red: 0.16, green: 0.22, blue: 0.3, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        context.setFillColor(CGColor(red: 0.72, green: 0.16, blue: 0.14, alpha: 1))
        context.fill(CGRect(x: 0, y: 680, width: size.width, height: 80))
        if let figure = DemoArt.figure(hue: 0.3) {
            context.draw(figure, in: CGRect(x: 90, y: 40, width: 420, height: 560))
        }
        return context.makeImage()
    }
}
