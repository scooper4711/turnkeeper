import DocumentCapture
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// The report's fields with the session's kept form beside them, to read the handwriting while typing (R14.28.4):
/// the form on the left where there is room for both, as on an iPad in landscape or the Mac, else above the
/// fields. The form scrolls and zooms on its own. Without a form to show, the fields have the sheet to
/// themselves.
struct ReportWithForm<Fields: View>: View {
    /// The kept form's PDF while it is shown; nil without one, or while the GM hides it.
    let pdf: Data?
    @ViewBuilder let fields: () -> Fields

    /// The narrowest sheet that holds the form and the fields side by side.
    static var sideBySideWidth: CGFloat { 900 }

    var body: some View {
        GeometryReader { geometry in
            let isWide = geometry.size.width >= Self.sideBySideWidth
            // One layout that turns, so the fields keep what is being typed when the device does.
            let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                if let pdf {
                    DocumentPageView(pdf: pdf)
                        // Room on the ground around the framed pages, which fill what they are given.
                        .painted { $0.paintedFrame().padding(20) } flat: { $0 }
                        .frame(width: isWide ? geometry.size.width * 0.55 : nil,
                               height: isWide ? nil : geometry.size.height * 0.42)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("The kept reporting form")
                        .accessibilityIdentifier("reportFormPages")
                    Divider()
                }
                fields()
            }
        }
    }
}

/// The report sheet's Form menu: Show or Hide Form once one is kept, and Scan Form (R14.28.1).
struct ReportFormMenu: View {
    let sessionID: UUID
    @Binding var showsForm: Bool
    @Environment(AppModel.self) private var model
    @PageSkin private var skin

    var body: some View {
        Menu {
            if model.orgPlayForm(of: sessionID) != nil {
                Button(showsForm ? "Hide Form" : "Show Form", systemImage: showsForm ? "eye.slash" : "eye") {
                    showsForm.toggle()
                }
            }
            Section(model.orgPlayForm(of: sessionID) == nil ? "Scan Form" : "Scan Form Again") {
                ScanFormItems(sessionID: sessionID)
            }
        } label: {
            // A painted plate in a toolbar stays empty with a `Label`: iOS 27 draws neither its icon nor its title
            // there, whatever its style (#366).
            if skin == nil {
                Label("Form", systemImage: "doc.viewfinder")
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "doc.viewfinder").accessibilityHidden(true)
                    Text("Form")
                }
            }
        }
        // A plate in the painted bar, as Cancel is; Flat, the toolbar's own menu.
        .skinMenu(.plain) { $0 }
        .accessibilityIdentifier("reportFormMenu")
    }
}
