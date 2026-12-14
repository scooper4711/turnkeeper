import ArtPieces
import BattleCards
import Bestiary
import PaintedSkins
import SwiftUI
import TurnkeeperKit

// Painting a detail page or a sheet (#336, R11.7): a guide for whoever paints a screen.
//
// The detail column and the sheets are pinned Flat (`PlannerView`, `unpaintedSheet()`); a screen opts in by itself,
// so a screen not painted yet stays as it was. Flat, every helper here returns what it was given.
//
// 1. Put `.paintedPage()` (a sheet: `.paintedSheet()`) on the grouped `Form` itself, or on a sheet's root view when
//    it has no form, inside any `NavigationStack`, and before the form's `.sheet`, `.alert` and
//    `.confirmationDialog`: what is attached after it stays outside the skin, so the system draws it in the device's
//    own appearance. A sheet opened from inside a row needs `.systemLook()` or its own `.paintedSheet()`.
// 2. Write each `Section` as a `PaintedSection`: same content, header and footer. It numbers its rows for the iPad's
//    faces by itself, whatever `ForEach` and `if` they come from. Only a `ForEach` with `onDelete` or `onMove` keeps
//    its `Section` and numbers its rows by hand (`paintedRow(_:of:in:)`, `paintedSectionHeader()`), until swiping
//    and dragging are seen to work through a `PaintedSection` on an iPad.
// 3. Ink (`PaintedControls.swift`): a row's label `.paintedLabel()`, its value `.paintedValue()`, small print
//    `.quiet()`. Never `.foregroundStyle(.secondary)` on a face: half an ink isn't readable there.
// 4. Controls: a text field `.paintedField()` (through `fieldLabel` it has it already), a `Menu` with a text label
//    `.paintedMenu()`, `LevelMenu` as it is, a button `.paintedButton(.plain / .primary / .destructive)`, a remove
//    icon `.paintedDanger()`, a segmented `Picker` `.paintedChoice(_:options:)`, a `DatePicker` as `ChipDatePicker`,
//    any chip `.paintedChip(selected:)` (`PaintedChips.swift`).
// 5. A view that asks which skin it is on (`@PageSkin`, for a prompt; its file imports PaintedSkins) must be a view
//    inside the painted form: the view that calls `paintedPage()` is outside it and reads none.
// 6. Don't change identifiers, labels or what a row holds; check `ios/UITests` before replacing a control.
//
// The person page (`OrgPlayPlayerView`) is the worked example:
//
//     Form {
//         PaintedSection {
//             TextField("Name", text: $draft.details.name).fieldLabel("Name")
//         } footer: {
//             if isGM { Text("This is you.") }
//         }
//         PaintedSection("Sessions") {
//             ForEach(sessions) { SessionRow($0) }
//             if sessions.isEmpty { Text("No sessions yet.").quiet() }
//         }
//         PaintedSection {
//             Button("Delete Person…", systemImage: "trash", role: .destructive) { deleting = player }
//                 .paintedButton(.destructive)
//         }
//     }
//     .formStyle(.grouped)
//     .paintedPage()
//     .confirmationDialog(…)

extension View {
    /// Paints a detail page's grouped `Form` in the selected campaign's skin: its ground, its sections as faces and,
    /// on an iPad, its bar. People has no campaign, so its pages take the skin of the campaign selected before it
    /// (`AppModel.game`), Pathfinder's when there was none. Flat, the form as it is.
    func paintedPage() -> some View {
        modifier(PaintedScope(game: nil, isSheet: false))
    }

    /// Paints a sheet's grouped `Form` as `paintedPage()` does, in `game`'s skin when the sheet belongs to another
    /// game than the selected campaign's. `systemLook()` and `unpaintedSheet()` stay for the system-styled ones.
    func paintedSheet(for game: Game? = nil) -> some View {
        modifier(PaintedScope(game: game, isSheet: true))
    }

    /// A row's part of its section's face on an iPad, numbered by hand: for a `Section` whose `ForEach` has
    /// `onDelete` or `onMove`. `count` is every row of the section. Elsewhere `PaintedSection` does it.
    func paintedRow(_ index: Int, of count: Int, in section: String) -> some View {
        skinFormRow(SkinFormRowPlace(section: section, index: index, count: count), edge: .section)
    }

    /// A section's header on the page's ground, for a `Section` that isn't a `PaintedSection`: gold in Parchment,
    /// over a cyan line in Starship.
    func paintedSectionHeader() -> some View {
        modifier(PaintedSectionHeader())
    }

    /// A section's footer on the page's ground, in its quiet ink, for a `Section` that isn't a `PaintedSection`.
    func paintedSectionFooter() -> some View {
        modifier(PaintedSectionFooter())
    }
}

extension EnvironmentValues {
    /// Whether a view is on a page or a sheet that `paintedPage()` or `paintedSheet()` paints.
    @Entry var isOnPaintedPage = false
}

/// The skin of the painted page or sheet a view is on; nil in Flat, and where the skin is only inherited, as in a
/// sheet opened from a board that isn't painted itself. The helpers paint by it, so they change nothing there.
@propertyWrapper
struct PageSkin: DynamicProperty {
    @Environment(\.skin) private var skin
    @Environment(\.isOnPaintedPage) private var isOnPaintedPage

    var wrappedValue: Skin? { isOnPaintedPage && skin.id != .flat ? skin : nil }
}

extension Skin {
    /// The colors the painted pages add to the kit's; none in Flat.
    var palette: PaintedPalette? {
        switch id {
        case .parchment: .parchment
        case .starship: .starship
        case .flat: nil
        }
    }
}

/// The type of what a painted page says about its rows: Roboto Condensed Bold, as the planner's painted rows.
@MainActor
enum PaintedType {
    static let label = Font.custom(FontName.condensedBold, size: TerminalRow.bodySize, relativeTo: .body)
    static let header = Font.custom(FontName.condensedBold, size: TerminalRow.bodySize + 2, relativeTo: .headline)
    static let chip = Font.custom(FontName.condensedBold, size: TerminalRow.bodySize - 2, relativeTo: .subheadline)
}

/// A `Section` of a painted form: the same content, header and footer, with the header and footer in the ground's
/// ink and, on an iPad, each row on its part of the section's face. Flat, the `Section` itself.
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
        if skin?.face(.section) == nil {
            Section { content } header: { header } footer: { footer }
        } else {
            Section { rows } header: { paintedHeader } footer: { footer.paintedSectionFooter() }
        }
    }

    /// No header stays none: the painted one fills the width, which would make a row of nothing.
    @ViewBuilder private var paintedHeader: some View {
        if Header.self != EmptyView.self { header.paintedSectionHeader() }
    }

    /// On iOS a section has no view of its own: every row paints its part of the face, and needs its place among
    /// the rows for it. The rows are counted as the form lays them out, so one added or removed moves the rest.
    @ViewBuilder private var rows: some View {
        #if os(iOS)
        Group(subviews: content) { rows in
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                row.paintedRow(index, of: rows.count, in: name)
            }
        }
        #else
        content
        #endif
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

/// Sets the skin of a page or a sheet, which the column and the sheets around it don't have, and paints its form.
private struct PaintedScope: ViewModifier {
    let game: Game?
    let isSheet: Bool
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content
            .modifier(PaintedForm(isSheet: isSheet))
            .boardSkin(for: game ?? model.game)
            // Above the faces, so that a sheet inside one can come back to the device's appearance (`systemLook()`).
            .recordingDeviceColorScheme()
    }
}

private struct PaintedForm: ViewModifier {
    let isSheet: Bool
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if let ground = skin.face(.background), skin.face(.section) != nil {
            content
                .skinForm(.section)
                .modifier(PaintedBar())
                .modifier(SheetGround(color: isSheet ? ground.ground.color : nil))
                .environment(\.isOnPaintedPage, true)
        } else {
            content
        }
    }
}

/// The skin's bar over a page or a sheet on iOS, with the title in it: a filled bar would cover a large title, which
/// lies in the page. The Mac's one toolbar spans the neutral Campaigns column too, and its sheets have no bar.
private struct PaintedBar: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        #if os(iOS)
        if let bar = skin.face(.bar) {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(bar.ground.color, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(bar.colorScheme, for: .navigationBar)
                .overlay(alignment: .top) { BarLine() }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Starship's cyan line along the bar's lower edge. It takes no room and no taps.
private struct BarLine: View {
    @Environment(\.skin) private var skin

    var body: some View {
        if let line = skin.palette?.line {
            HexColor(line).color.frame(height: 2).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// What shows of a sheet around its form (a Mac sheet's buttons, an iPhone's edges): the ground's color.
private struct SheetGround: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            content.presentationBackground(color)
        } else {
            content
        }
    }
}

private struct PaintedSectionHeader: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let skin, let ground = skin.face(.background) {
            content
                .font(PaintedType.header)
                .textCase(nil)
                // The line is the header's mark in Starship; without one the accent is (Parchment's gold).
                .foregroundStyle((skin.palette?.line == nil ? ground.ink.accent : ground.ink.primary).color)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { BarLine().offset(y: 4) }
        } else {
            content
        }
    }
}

private struct PaintedSectionFooter: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let ground = skin?.face(.background) {
            content.foregroundStyle(ground.ink.secondary.color)
        } else {
            content
        }
    }
}
