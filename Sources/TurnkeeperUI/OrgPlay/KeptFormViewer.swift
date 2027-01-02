import DocumentCapture
import PaintedSkins
import SwiftUI
import TurnkeeperKit
import UniformTypeIdentifiers

/// A session's kept form on the whole screen (R14.28.5): its pages, scrolled and zoomed, with Share as a PDF and
/// Remove, which asks first and closes the viewer.
struct KeptFormViewer: View {
    let session: OrgPlaySession
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isRemoving = false

    var body: some View {
        NavigationStack {
            Group {
                if let pdf {
                    DocumentPageView(pdf: pdf)
                        // Painted, the pages keep their colors in a frame, with room on the skin's ground around
                        // it: the pages fill what they are given.
                        .painted { $0.paintedFrame().padding(20) } flat: { $0 }
                        .ignoresSafeArea(edges: .bottom)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("The kept reporting form")
                        .accessibilityIdentifier("keptFormPages")
                } else {
                    ContentUnavailableView("No pages here", systemImage: "doc.text",
                                           description: Text("The form's pages aren't on this device."))
                }
            }
            .navigationTitle("Reporting form")
            .toolbar { toolbar }
            // Before the question attached below, which stays the system's.
            .paintedSheet(isFullScreen: Self.isFullScreen)
        }
        #if os(macOS)
        .frame(minWidth: 640, minHeight: 720)
        #endif
        .asksBeforeRemovingForm(of: session.id, isPresented: $isRemoving)
        .onChange(of: model.orgPlayForm(of: session.id) == nil) { _, isGone in
            if isGone { dismiss() }
        }
    }

    /// Whether the viewer takes the whole screen (`showsKeptForm`): on an iPhone and an iPad, not on the Mac.
    #if os(macOS)
    private static let isFullScreen = false
    #else
    private static let isFullScreen = true
    #endif

    private var pdf: Data? {
        model.orgPlayForm(of: session.id).flatMap(model.pdf(of:))
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        PaintedBarItem(.cancellationAction) {
            Button("Done") { dismiss() }.paintedButton()
        }
        ToolbarItemGroup(placement: .primaryAction) {
            if let pdf {
                let name = model.formShareName(of: session)
                ShareLink(item: KeptFormPDF(pdf: pdf, fileName: name), preview: SharePreview(name)) {
                    Label("Share as PDF", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("shareForm")
            }
        }
        // On the Mac at the other end of the sheet, away from Done and Share.
        ToolbarItem(placement: .besideSheetButtons) {
            Button("Remove Form…", systemImage: "trash", role: .destructive) { isRemoving = true }
                #if os(macOS)
                .paintedButton(.destructive)
                #else
                .paintedDanger()
                #endif
                .accessibilityIdentifier("removeFormFromViewer")
        }
    }
}

/// A kept form as the PDF the share sheet hands over, under a name that says which session it is.
struct KeptFormPDF: Transferable {
    let pdf: Data
    let fileName: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { $0.pdf }
            .suggestedFileName { $0.fileName }
    }
}

extension View {
    /// Shows a session's kept form over the window: the whole screen on an iPhone or iPad, a sheet on the Mac.
    func showsKeptForm(of session: OrgPlaySession, isPresented: Binding<Bool>) -> some View {
        #if os(macOS)
        sheet(isPresented: isPresented) { KeptFormViewer(session: session) }
        #else
        fullScreenCover(isPresented: isPresented) { KeptFormViewer(session: session) }
        #endif
    }
}
