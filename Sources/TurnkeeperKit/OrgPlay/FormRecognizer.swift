import CoreGraphics
import Foundation
import PictureText

/// What kept `FormRecognizer` from reading a form.
public enum FormRecognitionError: Error, LocalizedError {
    /// The form's file isn't a PDF with pages.
    case unreadablePDF
    /// Text recognition failed on a page, counted from 0.
    case recognitionFailed(page: Int, underlying: any Error)

    public var errorDescription: String? {
        switch self {
        case .unreadablePDF:
            "Reading the form failed: its file isn't a PDF with pages."
        case let .recognitionFailed(page, underlying):
            "Reading the form failed: text recognition on page \(page + 1): \(underlying.localizedDescription)"
        }
    }
}

/// Reads the text on a kept form's pages (R14.29.5) with the system's text recognition, on this device: nothing
/// leaves it. Handwriting will often defeat it, which is why what it reads is only ever proposed.
public enum FormRecognizer {
    /// How much larger than its PDF size a page is drawn before it is read: small handwriting needs the pixels.
    private static let scale = 2.0
    /// The longest side a drawn page gets, in pixels, so that a form scanned at full size stays a picture of a few
    /// megabytes.
    private static let longestSide = 2400.0

    /// The lines of text on every page of a form's PDF, page by page and top to bottom. Runs off the main actor,
    /// a page at a time; a canceled task stops with `CancellationError`, at the page it is on.
    public static func lines(inPDF pdf: Data) async throws -> [RecognizedLine] {
        guard let provider = CGDataProvider(data: pdf as CFData), let document = CGPDFDocument(provider),
              document.numberOfPages > 0 else { throw FormRecognitionError.unreadablePDF }
        var lines: [RecognizedLine] = []
        for number in 1...document.numberOfPages {
            try Task.checkCancellation()
            guard let image = document.page(at: number).flatMap(image(of:)) else { continue }
            lines += try await self.lines(in: image, page: number - 1)
        }
        return lines
    }

    /// The lines of text in a picture of a page, top to bottom, as the page's lines.
    public static func lines(in image: CGImage, page: Int) async throws -> [RecognizedLine] {
        do {
            return try await TextReader(languages: [Locale.Language(identifier: "en-US")]).lines(in: image)
                .map { line(of: $0, page: page) }
                .sorted { ($0.box.top, $0.box.left) < ($1.box.top, $1.box.left) }
        } catch let error as CancellationError {
            throw error
        } catch {
            throw FormRecognitionError.recognitionFailed(page: page, underlying: error)
        }
    }

    /// A page drawn on white at `scale`, upright as a viewer shows it; nil for a page without a size.
    static func image(of page: CGPDFPage) -> CGImage? {
        let box = page.getBoxRect(.cropBox)
        let isSideways = page.rotationAngle % 180 != 0
        let size = isSideways ? CGSize(width: box.height, height: box.width) : box.size
        guard size.width >= 1, size.height >= 1 else { return nil }
        let factor = min(scale, longestSide / max(size.width, size.height))
        let context = CGContext(data: nil, width: Int((size.width * factor).rounded()),
                                height: Int((size.height * factor).rounded()), bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        guard let context else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        // The drawing transform turns the page upright but never enlarges it, so the context does that.
        context.scaleBy(x: factor, y: factor)
        context.concatenate(page.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: size), rotate: 0,
                                                     preserveAspectRatio: true))
        context.drawPDFPage(page)
        return context.makeImage()
    }

    private static func line(of line: TextLine, page: Int) -> RecognizedLine {
        let box = LineBox(left: line.box.minX, top: line.box.minY, width: line.box.width, height: line.box.height)
        return RecognizedLine(text: line.text, page: page, box: box, confidence: line.confidence)
    }
}
