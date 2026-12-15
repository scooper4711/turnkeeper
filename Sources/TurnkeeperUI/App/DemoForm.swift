import CoreText
import DocumentCapture
import Foundation
import TurnkeeperKit

/// `--demo-form`: Scan Form offers Demo Form, a drawn page that comes in as a scan would. The simulator has no
/// camera, and the UI tests can't drive the system's pickers. People gets the form's first player, A. Player on
/// Kyra, without numbers: seated, theirs is the seat Read Form… fills in from the form (R14.29).
enum DemoForm {
    static var isWanted: Bool { ProcessInfo.processInfo.arguments.contains("--demo-form") }

    /// Adds the form's first player to People, with neither an Org Play ID nor a character number.
    @MainActor
    static func addPlayer(to model: AppModel) {
        var player = OrgPlayPlayer(name: "A. Player")
        player.characters = [OrgPlayCharacter(name: "Kyra", level: 3)]
        model.library.save(player)
    }

    /// The page's rows, each cell on its own, as a form's columns are: the system's text recognition then reads
    /// them as separate pieces on a device as on a Mac, instead of one string that runs a number into a name.
    private static let rows: [[String]] = [
        ["Event Reporting Form (demo)"], [], ["Event # 7654321", "Scenario #7-99", "GM # 123456-2001"], [],
        ["A. Player", "123456-2003", "Kyra"], ["B. Player", "200001-2002", "Ezren"]
    ]
    private static let columns: [CGFloat] = [56, 220, 380]

    /// One letter-size page of made-up players, as a document; nil when it can't be drawn.
    static func document() -> CapturedDocument? {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("TurnkeeperDemoForm-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: file) }
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let context = CGContext(file as CFURL, mediaBox: &box, nil) else { return nil }
        context.beginPDFPage(nil)
        let font = CTFontCreateWithName("Helvetica" as CFString, 16, nil)
        for (index, cells) in rows.enumerated() {
            for (column, text) in cells.enumerated() {
                let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font]
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
                context.textPosition = CGPoint(x: columns[column], y: 720 - CGFloat(index) * 28)
                CTLineDraw(line, context)
            }
        }
        context.endPDFPage()
        context.closePDF()
        return DocumentPDF.document(from: [file])
    }
}
