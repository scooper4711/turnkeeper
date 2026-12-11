import CoreText
import DocumentCapture
import Foundation

/// `--demo-form`: Scan Form offers Demo Form, a drawn page that comes in as a scan would. The simulator has no
/// camera, and the UI tests can't drive the system's pickers.
enum DemoForm {
    static var isWanted: Bool { ProcessInfo.processInfo.arguments.contains("--demo-form") }

    private static let lines = [
        "Event Reporting Form (demo)", "", "Event # 7654321     Scenario #7-99     GM # 123456-2001", "",
        "A. Player     123456-2003     Kyra", "B. Player     200001-2002     Ezren"
    ]

    /// One letter-size page of made-up players, as a document; nil when it can't be drawn.
    static func document() -> CapturedDocument? {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("TurnkeeperDemoForm-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: file) }
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let context = CGContext(file as CFURL, mediaBox: &box, nil) else { return nil }
        context.beginPDFPage(nil)
        let font = CTFontCreateWithName("Helvetica" as CFString, 16, nil)
        for (index, text) in lines.enumerated() {
            let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font]
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            context.textPosition = CGPoint(x: 56, y: 720 - CGFloat(index) * 28)
            CTLineDraw(line, context)
        }
        context.endPDFPage()
        context.closePDF()
        return DocumentPDF.document(from: [file])
    }
}
