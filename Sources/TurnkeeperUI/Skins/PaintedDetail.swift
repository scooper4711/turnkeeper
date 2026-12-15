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
// A painted skin makes the whole app dark (`skinAppearance(for:)`, R11.8); faces set their own scheme.
//
// 1. Put `.paintedPage()` (a sheet: `.paintedSheet()`) on the grouped `Form` itself, or on a sheet's root view when
//    it has no form, inside any `NavigationStack`, and before the form's `.sheet`, `.alert` and
//    `.confirmationDialog`: what is attached after it stays outside the skin, so the system draws it in the device's
//    own appearance. A sheet or popover opened from inside a row needs `.systemLook()` or its own
//    `.paintedSheet()`: without one it takes the page's skin along, and every helper in it draws wells and accent
//    labels on a ground the system draws.
// 2. Write each `Section` as a `PaintedSection`: same content, header and footer. It numbers its rows for the iPad's
//    faces by itself, whatever `ForEach` and `if` they come from. Only a `ForEach` with `onDelete` or `onMove` keeps
//    its `Section` and numbers its rows by hand (`paintedRow(_:of:in:)`, `paintedSectionHeader()`), until swiping
//    and dragging are seen to work through a `PaintedSection` on an iPad.
// 3. Ink (`PaintedControls.swift`): a row's label `.paintedLabel()`, its value `.paintedValue()`, small print
//    `.quiet()`, a heading among the rows `.skinInk(.accent) { … }`. Never `.foregroundStyle(.secondary)` on a face:
//    half an ink isn't readable there. A header and a footer lie on the ground and have its ink already. A label
//    with a value nobody types is `PaintedLabeledValue("Org Play ID", value: id)`, not a `LabeledContent` of the two
//    inks: it reads for VoiceOver as one element, "Org Play ID, 123456", as Flat's row does, where the two inks
//    would split it in two. Not in a button's label, which is one element already.
// 4. Controls: a text field `.paintedField()` (through `fieldLabel` it has it already), a `Menu` with a text label
//    `.paintedMenu()`, `LevelMenu` as it is, a button `.paintedButton(.plain / .primary / .destructive)`, a remove
//    icon `.paintedDanger()`, a segmented `Picker` `.paintedChoice(_:options:)`, a `DatePicker` as `ChipDatePicker`,
//    any chip `.paintedChip(selected:)` (`PaintedChips.swift`). A control the system tints, in the accent: a menu
//    `Picker` in a row or an icon-only `Menu` `.paintedAccent()`, in the rows' type; a stepper, a switch, an icon
//    button or a picker whose choice keeps its own type `.paintedAccent(font: .system)`. One helper for all of them.
//    A sheet's bar button is a `PaintedBarItem`, not a `ToolbarItem`, around its `.paintedButton()`: in a plain
//    item iOS cuts its words to fit a round capsule.
// 5. Give every text field a painted prompt, a multi-line one too: the system's gray is too faint in a well, and
//    a field with a hidden label has no other name. It is the well's ink in italics, readable as any text (R11.5).
//    `prompt: Text("Name").paintedPrompt(on: skin)`, or `skin.map { Text("Notes").paintedPrompt(on: $0) }` where
//    Flat has none. `skin` is the view's `@PageSkin` (its file imports PaintedSkins), and the view must be one
//    inside the painted form: the view that calls `paintedPage()` is outside it and reads none. Where there is no
//    such view, wrap the field in `PageSkinReader { skin in … }`, the one reader of the page's skin.
// 6. Don't change identifiers, labels or what a row holds; check `ios/UITests` before replacing a control.
// 7. A `List` has no section faces on the Mac. In a List, either paint the page or sheet on iOS only (the system's
//    on the Mac), or keep each face-inked section a plain `Section` on the Mac (as TableBuddyPicker's
//    IconicLevelSection does). Never leave a PaintedSection in a Mac List.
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

/// A painted sheet's Cancel, Add or Save in the bar:
/// `PaintedBarItem(.cancellationAction) { Button(…).paintedButton() }`. Painted on iOS 26, the bar would put the
/// plate in a glass capsule of its own, sized for an icon, and cut its words to "Ca…": here the plate is its own
/// background and as wide as its words. Flat, a `ToolbarItem` as before.
struct PaintedBarItem<Content: View>: ToolbarContent {
    let placement: ToolbarItemPlacement
    let content: Content
    @PageSkin private var skin

    init(_ placement: ToolbarItemPlacement, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }

    var body: some ToolbarContent {
        #if os(iOS)
        if #available(iOS 26, *) {
            item.sharedBackgroundVisibility(skin == nil ? .automatic : .hidden)
        } else {
            item
        }
        #else
        item
        #endif
    }

    private var item: some ToolbarContent {
        ToolbarItem(placement: placement) {
            if skin == nil {
                content
            } else {
                content.fixedSize()
            }
        }
    }
}

/// Hands its content the skin of the painted page it is on, as `@PageSkin` reads it, for a view written where there
/// is no `@PageSkin` to read: a text field's prompt (`paintedPrompt(on:)`) in a view that is outside the painted
/// form, such as the one that paints it, or a row in a closure. The one such reader: don't add another.
struct PageSkinReader<Content: View>: View {
    @ViewBuilder let content: (Skin?) -> Content
    @PageSkin private var skin

    var body: some View {
        content(skin)
    }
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
