import ArtPieces
import PaintedSkins
import Testing
import TurnkeeperKit

/// The painted pages' own colors read on the kit's faces they are used on (R11.5: 4.5 to 1).
@Suite("Painted palette")
struct PaintedPaletteTests {
    /// A palette with its skin's faces, as Turnkeeper's catalog adds them.
    struct Painted: Sendable, CustomTestStringConvertible {
        let name: String
        let palette: PaintedPalette
        let table: SkinTable

        var testDescription: String { name }

        func ground(_ slot: SkinSlot) throws -> HexColor {
            try #require(table.faces[slot]).ground
        }
    }

    static let skins = [
        Painted(name: "Parchment", palette: .parchment, table: .parchment.adding(.edges).adding(.forms)),
        Painted(name: "Starship", palette: .starship, table: .starship.adding(.edges).adding(.forms))
    ]

    @Test("Danger ink reads on a section's face", arguments: skins)
    func dangerReadsOnASection(_ skin: Painted) throws {
        let contrast = Contrast.ratio(HexColor(skin.palette.danger), try skin.ground(.section))
        #expect(contrast >= Contrast.readable)
    }

    @Test("A destructive button's ink reads on its plate", arguments: skins)
    func destructiveInkReadsOnItsPlate(_ skin: Painted) {
        let contrast = Contrast.ratio(HexColor(skin.palette.destructiveInk), HexColor(skin.palette.destructivePlate))
        #expect(contrast >= Contrast.readable)
    }

    @Test("A chip's ink reads on the chosen chip", arguments: skins)
    func chipInkReadsOnTheChosenChip(_ skin: Painted) throws {
        let ink = try #require(skin.table.faces[.chip]).ink.primary
        #expect(Contrast.ratio(ink, HexColor(skin.palette.selectedChip)) >= Contrast.readable)
    }

    @Test("A section's header reads on the page's ground", arguments: skins)
    func headerReadsOnTheGround(_ skin: Painted) throws {
        let ground = try #require(skin.table.faces[.background])
        #expect(Contrast.ratio(ground.ink.accent, ground.ground) >= Contrast.readable)
        #expect(Contrast.ratio(ground.ink.primary, ground.ground) >= Contrast.readable)
        #expect(Contrast.ratio(ground.ink.secondary, ground.ground) >= Contrast.readable)
    }

    @Test("A label's accent reads on a section's face and in a field's well", arguments: skins)
    func accentReadsOnASection(_ skin: Painted) throws {
        let section = try #require(skin.table.faces[.section])
        #expect(Contrast.ratio(section.ink.accent, section.ground) >= Contrast.readable)
        #expect(try #require(skin.table.faces[.field]).leastContrast() >= Contrast.readable)
    }

    /// What a `PaintedSection` gives its rows: a value's ink, small print's (`quiet()`) and a heading's or a label's
    /// accent are the face's own, not the ground's, which is pale on parchment.
    @Test("A row's inks read on its section's face", arguments: skins)
    func rowInksReadOnASection(_ skin: Painted) throws {
        let section = try #require(skin.table.faces[.section])
        #expect(Contrast.ratio(section.ink.primary, section.ground) >= Contrast.readable)
        #expect(Contrast.ratio(section.ink.secondary, section.ground) >= Contrast.readable)
        #expect(Contrast.ratio(section.ink.accent, section.ground) >= Contrast.readable)
    }

    /// A prompt is the well's quiet ink at full strength (`paintedPrompt(on:)`). A well is the same in the device's
    /// light and dark appearance: a face has one ground and one ink, and sets the color scheme its ink needs.
    @Test("A prompt reads in its well", arguments: skins)
    func promptReadsInItsWell(_ skin: Painted) throws {
        let well = try #require(skin.table.faces[.field])
        #expect(Contrast.ratio(well.ink.secondary, well.ground) >= Contrast.readable)
    }

    @Test("Only Starship draws a line under its bars")
    func onlyStarshipHasALine() {
        #expect(PaintedPalette.parchment.line == nil)
        #expect(PaintedPalette.starship.line == 0x28B0D6)
    }
}
