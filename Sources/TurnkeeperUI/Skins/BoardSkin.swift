import ArtPieces
import BattleCards
import Bestiary
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// The style preference, kept per device.
enum BoardStyle {
    static let key = "boardStyle"
    static let standard = SkinStyle.painted

    /// The battle cards' UI art in a style. Chosen Flat, the cards use no Rexard art either; without the skins' art
    /// they keep theirs.
    static func cardArt(_ style: SkinStyle, bestiary: BestiaryStore) -> CardArtPieces {
        CardArtPieces(folder: style == .flat ? nil : bestiary.cardArtFolder)
    }

    /// The style this device keeps.
    static var current: SkinStyle {
        UserDefaults.standard.string(forKey: key).flatMap(SkinStyle.init(rawValue:)) ?? standard
    }
}

extension SkinSlot {
    /// A combatant's strip on the ladder.
    static let strip = SkinSlot(rawValue: "strip")
    /// The strip of whoever is up.
    static let stripCurrent = SkinSlot(rawValue: "stripCurrent")
}

/// Turnkeeper's skins: the shared tables with its strip, and its icons.
enum BoardSkins {
    static let catalog = SkinCatalog(tables: [.parchment.withPlanner.adding(parchmentStrips),
                                              .starship.withPlanner.adding(starshipStrips)],
                                     extraPieces: Set(OutcomeIcon.allCases.map(\.rawValue)))

    private static let light = SkinInk(primary: 0xFFFFFF, secondary: 0xFFF4DC, accent: 0xFFE27A)
    private static let dark = SkinInk(primary: 0x04121A, secondary: 0x04121A, accent: 0x3A0800)

    static let parchmentStrips: [SkinSlot: SkinFace] = {
        let stone = SkinLayer(.tinted("parchment-row-stone", standard: 0x4C4A48), caps: .all(0.3), tallest: 80)
        // The Player Core's gold, as the kit's selected rows (tabletop-kit#153).
        let gold = SkinLayer(.shaded("parchment-frame", 0xDDBC75), caps: .all(0.3), tallest: 80)
        return [.strip: face([stone], shade: 1, color: 0x4C4A48, ink: light),
                .stripCurrent: face([stone, gold], shade: 1.25, color: 0x4C4A48, ink: light)]
    }()

    /// Hexagons with a side's edge on a dark plate, and filled for whoever is up.
    static let starshipStrips: [SkinSlot: SkinFace] = {
        let plate = SkinLayer(.tinted("starship-button", standard: 0xC4CCD2), caps: .all(0.28), tallest: 80)
            .reaching(.all(0.2)).cut(to: .plate)
        let edge = SkinLayer(.tintedOutline(standard: 0xC4CCD2, thickness: 2.5)).cut(to: .plate)
        return [.strip: face([plate, edge], shade: 0.3, color: 0xC4CCD2, ink: light),
                .stripCurrent: face([plate, edge], shade: 1, color: 0xC4CCD2, ink: dark)]
    }()

    private static func face(_ layers: [SkinLayer], shade: Double, color: HexColor,
                             ink: SkinInk) -> SkinFace {
        var face = SkinFace([layers[0].shaded(by: shade)] + layers.dropFirst(),
                            ground: color.scaled(by: shade), ink: ink)
        face.isTextShadowed = ink == light
        return face
    }
}

/// The icons on the result buttons.
enum OutcomeIcon: String, CaseIterable {
    case criticalSuccess = "icon-critical-success"
    case success = "icon-success"
    case failure = "icon-failure"
    case criticalFailure = "icon-critical-failure"
    case noCheck = "icon-no-check"
}

extension Magnet {
    var hex: HexColor {
        switch self {
        case .red: 0xB3261E
        case .blue: 0x1F5FAF
        case .green: 0x2E7D32
        case .gray: 0x6B6B6B
        }
    }
}

extension Skin {
    /// A strip's color by its magnet: the skin's red, blue, green or gray.
    func stripTint(_ magnet: Magnet) -> SkinTint {
        switch (id, magnet) {
        case (.starship, .red): .color(0xF0564A)
        case (.starship, .blue): .color(0x4DB4FF)
        case (.starship, .green): .color(0x4FD884)
        case (.starship, .gray): .color(0xC4CCD2)
        case (_, .red): .color(0x7E1F18)
        case (_, .blue): .color(0x1D4470)
        case (_, .green): .color(0x2A5A2C)
        case (_, .gray): .color(0x4C4A48)
        }
    }

    /// What a plate's points take of each side.
    var plateInset: CGFloat { id == .starship ? 12 : 0 }
}

/// A strip's outline: a hexagon in Starship, as its plate is.
struct StripShape: InsettableShape {
    let skin: SkinID
    var inset: CGFloat = 0

    /// What shows a strip lifted off the ladder.
    static var lifted: ContentShapeKinds {
        #if os(macOS)
        .dragPreview
        #else
        [.contextMenuPreview, .dragPreview]
        #endif
    }

    func inset(by amount: CGFloat) -> StripShape { StripShape(skin: skin, inset: inset + amount) }

    func path(in frame: CGRect) -> Path {
        let rect = frame.insetBy(dx: inset, dy: inset)
        guard skin == .starship else { return Path(roundedRect: rect, cornerRadius: max(10 - inset, 0)) }
        let point = min(rect.height * 0.3, rect.width * 0.4)
        return Path { path in
            path.addLines([CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.minX + point, y: rect.minY),
                           CGPoint(x: rect.maxX - point, y: rect.minY), CGPoint(x: rect.maxX, y: rect.midY),
                           CGPoint(x: rect.maxX - point, y: rect.maxY), CGPoint(x: rect.minX + point, y: rect.maxY)])
            path.closeSubpath()
        }
    }
}

/// A name in Starship is in the battle card's type.
struct PlateNameStyle: ViewModifier {
    let flat: Font
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        content
            .font(skin.id == .starship ? .custom(FontName.condensedBold, size: 19, relativeTo: .headline) : flat)
            .textCase(skin.id == .starship ? .uppercase : nil)
    }
}

extension View {
    /// The skin and theme of a game's boards, by this device's style.
    func boardSkin(for game: Game) -> some View { modifier(BoardSkinModifier(game: game)) }

    /// A window's appearance, set once at its root: dark while a skin is painted, the system's in Flat (#229, R11.8).
    func skinAppearance(for game: Game) -> some View { modifier(SkinAppearance(game: game)) }
}

extension BoardSkins {
    /// A game's skin in a style: Flat where its art is missing.
    @MainActor
    static func skin(_ style: SkinStyle, for game: Game, art: SkinArt) -> Skin {
        catalog.skin(style, for: game == .starfinder ? .starfinder : .pathfinder, art: art)
    }
}

extension Skin {
    /// The app's appearance in this skin: painted is always dark, whatever the system's (#229); Flat follows it.
    var appColorScheme: ColorScheme? { id == .flat ? nil : .dark }
}

/// The preference sets the Mac window's appearance, title bar and toolbar included, and the iPad scene's; what the
/// window presents (sheets, popovers, alerts) takes it from there.
private struct SkinAppearance: ViewModifier {
    let game: Game
    @Environment(AppModel.self) private var model
    @AppStorage(BoardStyle.key) private var style = BoardStyle.standard

    func body(content: Content) -> some View {
        content.preferredColorScheme(BoardSkins.skin(style, for: game, art: model.skinArt).appColorScheme)
    }
}

private struct BoardSkinModifier: ViewModifier {
    let game: Game
    @Environment(AppModel.self) private var model
    @AppStorage(BoardStyle.key) private var style = BoardStyle.standard

    func body(content: Content) -> some View {
        let skin = BoardSkins.skin(style, for: game, art: model.skinArt)
        return content
            .environment(\.skin, skin)
            .environment(\.boardTheme, BoardTheme.forGame(game).painted(by: skin))
            .environment(\.cardArt, BoardStyle.cardArt(style, bestiary: model.bestiary))
    }
}

extension BoardTheme {
    /// The theme in a skin's colors; a theme no skin paints is itself.
    func painted(by skin: Skin) -> BoardTheme {
        guard let panel = skin.face(.panel) else { return self }
        var theme = self
        theme.ink = panel.ink.primary.color
        theme.secondaryInk = panel.ink.secondary.color
        theme.accent = panel.ink.accent.color
        return theme
    }
}

/// Painted or Flat, for a menu.
struct BoardStylePicker: View {
    @Environment(AppModel.self) private var model
    @AppStorage(BoardStyle.key) private var style = BoardStyle.standard

    var body: some View {
        if !BoardSkins.catalog.completeSkins(in: model.skinArt).isEmpty {
            Picker("Style", selection: $style) {
                ForEach(SkinStyle.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
        }
    }
}

extension SkinTable {
    /// The kit's groups the planner paints with: edges for its sections, forms for its headers and fields, levels.
    var withPlanner: SkinTable { adding(.edges).adding(.forms).adding(.levels) }
}
