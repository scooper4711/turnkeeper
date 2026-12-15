#if canImport(Vision)
import CoreGraphics
import CoreText
import Foundation
import PDFKit
import Testing
import Vision
@testable import TurnkeeperKit

/// Pages drawn for the recognizer, as `--demo-form` draws its form: printed lines of made-up players.
private enum DrawnForm {
    static let lines = [
        "Event Reporting Form (demo)", "", "Event # 123456     Scenario #7-99     GM # 123456-2001", "",
        "A. Player     123456-2003     Kyra", "B. Player     200002-2002     Ezren"
    ]

    /// A PDF of one page of `size` with the lines from its top, in 16 pt Helvetica.
    static func pdf(_ lines: [String] = lines, size: CGSize = CGSize(width: 612, height: 792)) -> Data {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: size)
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        context.beginPDFPage(nil)
        draw(lines, in: context, top: size.height - 72)
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    /// A small white picture with one line of text.
    static func picture(of text: String) -> CGImage? {
        let context = CGContext(data: nil, width: 400, height: 80, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        guard let context else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 80))
        draw([text], in: context, top: 30, fontSize: 32)
        return context.makeImage()
    }

    private static func draw(_ lines: [String], in context: CGContext, top: CGFloat, fontSize: CGFloat = 16) {
        let font = CTFontCreateWithName("Helvetica" as CFString, fontSize, nil)
        let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font]
        for (index, text) in lines.enumerated() {
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            context.textPosition = CGPoint(x: 56, y: top - CGFloat(index) * 28)
            CTLineDraw(line, context)
        }
    }
}

/// Whether Vision reads text on this machine: on some hosted CI virtual machines it finds nothing in any picture.
private let visionReadsText: Bool = {
    guard let picture = DrawnForm.picture(of: "123456-2003") else { return false }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    guard (try? VNImageRequestHandler(cgImage: picture).perform([request])) != nil else { return false }
    return (request.results ?? []).contains { $0.topCandidates(1).first?.string.contains("123456-2003") == true }
}()

/// One suite, one read at a time: each read holds a thread for as long as Vision takes.
@Suite("Reading a form: text recognition", .serialized,
       .enabled(if: visionReadsText, "Vision can't read text on this machine"))
struct FormRecognizerTests {
    @Test("The numbers printed on a page like the demo form's are read, each for its seat")
    func readsThePrintedForm() async throws {
        let lines = try await FormRecognizer.lines(inPDF: DrawnForm.pdf())
        #expect(lines.contains { $0.text.contains("123456-2003") }, "read: \(lines.map(\.text))")
        #expect(lines.allSatisfy { $0.page == 0 && $0.confidence >= FormReading.leastConfidence })
        #expect(lines.allSatisfy { (0...1).contains($0.box.top) && (0...1).contains($0.box.left) })
        #expect(lines.map(\.box.top) == lines.map(\.box.top).sorted(), "top to bottom")
        let title = try #require(lines.first)
        #expect(title.text.hasPrefix("Event Reporting Form") && title.box.top < 0.2, "the top line is at the top")

        let seats = [FormFixture.seat("B. Player", "Ezren"), FormFixture.seat("A. Player", "Kyra")]
        let (library, session) = FormFixture.session(seats)
        let reading = library.formReading(of: lines, for: session)
        #expect(reading.findings.map(\.number.text) == ["200002-2002", "123456-2003"])
        #expect(reading.unassigned.isEmpty, "the GM's number is no player's: \(reading.unassigned)")
    }

    @Test("A task canceled while a picture is read stops with a cancellation")
    func cancelsARead() async throws {
        let picture = try #require(DrawnForm.picture(of: "123456-2003"))
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await FormRecognizer.lines(in: picture, page: 0)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}

@Suite("Reading a form: its pages as pictures")
struct FormPagePictureTests {
    @Test("A file that isn't a PDF with pages is refused, and says so")
    func unreadable() async {
        await #expect(throws: FormRecognitionError.self) {
            try await FormRecognizer.lines(inPDF: Data("not a PDF".utf8))
        }
        #expect(FormRecognitionError.unreadablePDF.localizedDescription.hasPrefix("Reading the form failed"))
        let failed = FormRecognitionError.recognitionFailed(page: 1, underlying: CancellationError())
        #expect(failed.localizedDescription.contains("page 2"))
    }

    @Test("A canceled task reads no page")
    func cancelsBeforeAPage() async {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await FormRecognizer.lines(inPDF: DrawnForm.pdf())
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @Test("A page is drawn at twice its size, and a very large one no longer than 2400 pixels")
    func pageSize() throws {
        let letter = try #require(page(of: DrawnForm.pdf()).flatMap(FormRecognizer.image(of:)))
        #expect(letter.width == 1224 && letter.height == 1584)
        let large = DrawnForm.pdf(["A. Player"], size: CGSize(width: 3000, height: 4800))
        let picture = try #require(page(of: large).flatMap(FormRecognizer.image(of:)))
        #expect(picture.width == 1500 && picture.height == 2400)
    }

    @Test("A page turned on its side is drawn upright, as a viewer shows it")
    func turnedPage() throws {
        let document = try #require(PDFDocument(data: DrawnForm.pdf()))
        document.page(at: 0)?.rotation = 90
        let turned = try #require(document.dataRepresentation())
        let picture = try #require(page(of: turned).flatMap(FormRecognizer.image(of:)))
        #expect(picture.width == 1584 && picture.height == 1224)
    }

    private func page(of pdf: Data) -> CGPDFPage? {
        CGDataProvider(data: pdf as CFData).flatMap { CGPDFDocument($0) }?.page(at: 1)
    }
}
#endif
