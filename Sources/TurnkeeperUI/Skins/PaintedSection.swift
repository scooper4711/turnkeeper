import PaintedSkins
import SwiftUI

/// A `Section` of a painted form: the same content, header and footer, with the header and footer in the ground's
/// ink and, on an iPad, each row on its part of the section's face. Flat, the `Section` itself. The guide is in
/// `PaintedDetail.swift`.
struct PaintedSection<Content: View, Header: View, Footer: View>: View {
    private let content: Content
    private let header: Header
    private let footer: Footer
    @PageSkin private var skin
    /// The section's name in its form's layout: its own, so no two sections share one.
    @State private var name = UUID().uuidString

    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header,
         @ViewBuilder footer: () -> Footer) {
        self.content = content()
        self.header = header()
        self.footer = footer()
    }

    var body: some View {
        if let face = skin?.face(.section) {
            Section { rows(on: face) } header: { paintedHeader } footer: { footer.paintedSectionFooter() }
        } else {
            Section { content } header: { header } footer: { footer }
        }
    }

    /// No header stays none: the painted one fills the width, which would make a row of nothing.
    @ViewBuilder private var paintedHeader: some View {
        if Header.self != EmptyView.self { header.paintedSectionHeader() }
    }

    /// On iOS a section has no view of its own: every row paints its part of the face, and needs its place among
    /// the rows for it. The rows are counted as the form lays them out, so one added or removed moves the rest.
    @ViewBuilder
    private func rows(on face: SkinFace) -> some View {
        #if os(iOS)
        Group(subviews: inked(for: face)) { rows in
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                row.paintedRow(index, of: rows.count, in: name)
            }
        }
        #else
        inked(for: face)
        #endif
    }

    /// The rows with the face's ink already around them. A form finds its rows by running the bodies of the views
    /// that make them, here, on the page's ground: a row that is itself a text asking for an ink (`quiet()`,
    /// `skinInk(_:flat:)`, `paintedLabel()`) would get the ground's, pale on the face. What a row holds further in
    /// is asked for inside the row, and was right already.
    private func inked(for face: SkinFace) -> some View {
        content
            .environment(\.skinInk, face.ink)
            .environment(\.colorScheme, face.colorScheme)
    }
}

extension PaintedSection where Header == EmptyView, Footer == EmptyView {
    init(@ViewBuilder content: () -> Content) {
        self.init(content: content, header: { EmptyView() }, footer: { EmptyView() })
    }
}

extension PaintedSection where Header == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(content: content, header: { EmptyView() }, footer: footer)
    }
}

extension PaintedSection where Header == Text, Footer == EmptyView {
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(title) }, footer: { EmptyView() })
    }
}

extension PaintedSection where Header == Text {
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(content: content, header: { Text(title) }, footer: footer)
    }
}
