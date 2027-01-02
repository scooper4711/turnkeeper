import DocumentCapture
import SwiftUI
import TurnkeeperKit

/// Scan Form in one place, the planner or the report sheet (R14.28.1): the capture under way, the session it is
/// for, and a scan waiting for Replace or Add Pages. Each place has its own, since a picker comes up over the view
/// that presents it.
@Observable
@MainActor
final class FormScan {
    var request: DocumentCaptureRequest?
    /// The session the capture is for. It stays after the picker has closed: the document arrives after that.
    private(set) var sessionID: UUID?
    /// A scan for a session that already has a form, until the GM says what to do with it.
    var pending: PendingForm?

    /// Where a form can come from: the camera scanner, photos and files on an iPhone or iPad; files on the Mac.
    static var sources: DocumentCaptureSources {
        #if os(macOS)
        .files
        #else
        .all
        #endif
    }

    static var titles: DocumentCaptureTitles {
        #if os(macOS)
        DocumentCaptureTitles(files: "Attach Form…")
        #else
        DocumentCaptureTitles(camera: "Scan with Camera…")
        #endif
    }

    func start(_ request: DocumentCaptureRequest?, for sessionID: UUID) {
        self.sessionID = sessionID
        self.request = request
    }

    /// The capture a session's menu items start, and show as under way.
    func request(for sessionID: UUID) -> Binding<DocumentCaptureRequest?> {
        Binding {
            self.sessionID == sessionID ? self.request : nil
        } set: { request in
            self.start(request, for: sessionID)
        }
    }

    /// Keeps the document as the session's form, or asks first when the session has one (R14.28.2).
    func take(_ document: CapturedDocument, for sessionID: UUID, in model: AppModel) {
        if model.orgPlayForm(of: sessionID) == nil {
            model.keepForm(document, of: sessionID)
        } else {
            ask(PendingForm(sessionID: sessionID, document: document))
        }
    }

    /// How long a closing picker is given before the question is asked.
    static let pickerDismissal = Duration.milliseconds(700)

    /// Asks Replace or Add Pages once the picker has gone. The kit hands over a photo or file choice while its
    /// picker is still closing (it waits only for the scanner), and an alert presented then is dropped silently.
    private func ask(_ form: PendingForm) {
        Task {
            try? await Task.sleep(for: Self.pickerDismissal)
            pending = form
        }
    }
}

/// A scan that came in for a session with a kept form.
struct PendingForm {
    let sessionID: UUID
    let document: CapturedDocument
}

extension View {
    /// Presents what `scan` asks for over this view: the scanner or a picker, then Replace or Add Pages when the
    /// session has a form already. The views inside find `scan` in the environment, for their Scan Form.
    func formScanHost(_ scan: FormScan) -> some View {
        modifier(FormScanHost(scan: scan))
    }
}

private struct FormScanHost: ViewModifier {
    @Bindable var scan: FormScan
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content
            .environment(scan)
            .documentCapture(request: $scan.request, sources: FormScan.sources) { document in
                guard let sessionID = scan.sessionID else { return }
                scan.take(document, for: sessionID, in: model)
            }
            .alert("This session already has a form", isPresented: isAsking, presenting: scan.pending) { pending in
                Button("Replace", role: .destructive) { model.keepForm(pending.document, of: pending.sessionID) }
                Button("Add Pages") { model.addFormPages(pending.document, of: pending.sessionID) }
                Button("Cancel", role: .cancel) {}
            } message: { pending in
                Text(question(for: pending))
            }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { scan.pending != nil }, set: { isShown in if !isShown { scan.pending = nil } })
    }

    private func question(for pending: PendingForm) -> String {
        let kept = model.orgPlayForm(of: pending.sessionID)?.pageCount ?? 0
        return "Replace the \(FormPages.count(kept)) kept with the \(FormPages.count(pending.document.pageCount)) "
            + "you just scanned, or add them after the ones kept?"
    }
}

/// "1 page", "2 pages".
enum FormPages {
    static func count(_ pages: Int) -> String {
        pages == 1 ? "1 page" : "\(pages) pages"
    }
}

/// The items that start a scan for a session, for a menu: the camera scanner, the photo library and files on an
/// iPhone or iPad, Attach Form… on the Mac. `--demo-form` adds Demo Form, which hands over a drawn page as a scan
/// would, for the UI tests: a simulator has no camera.
struct ScanFormItems: View {
    let sessionID: UUID
    @Environment(FormScan.self) private var scan
    @Environment(AppModel.self) private var model

    var body: some View {
        DocumentCaptureItems(request: scan.request(for: sessionID), sources: FormScan.sources,
                             titles: FormScan.titles)
        if model.demoOptions.hasForm {
            Button("Demo Form", systemImage: "doc.richtext") {
                if let document = DemoForm.document() { scan.take(document, for: sessionID, in: model) }
            }
        }
    }
}

/// Scan Form for a session (R14.28.1): a menu of where the form comes from. On the Mac, where it only comes from
/// files, it is Attach Form… itself.
struct ScanFormMenu: View {
    let sessionID: UUID
    @Environment(AppModel.self) private var model

    var body: some View {
        #if os(macOS)
        if model.demoOptions.hasForm { menu } else { ScanFormItems(sessionID: sessionID) }
        #else
        menu
        #endif
    }

    private var menu: some View {
        Menu {
            ScanFormItems(sessionID: sessionID)
        } label: {
            Label(title, systemImage: "doc.viewfinder").fillingRow()
        }
        .accessibilityIdentifier("scanForm")
    }

    private var title: String {
        model.orgPlayForm(of: sessionID) == nil ? "Scan Form" : "Scan Form Again"
    }
}
