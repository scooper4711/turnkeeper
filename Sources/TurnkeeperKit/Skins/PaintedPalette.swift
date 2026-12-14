/// The colors Turnkeeper's painted pages add to the kit's skins (#336, R11.7), as 0xRRGGBB. Each is ink that must
/// read at 4.5 to 1 on the face it lies on, or a ground under a face's own ink: the tests check them against the
/// kit's faces.
public struct PaintedPalette: Sendable, Equatable {
    /// A destructive control straight on a section's face: a remove button, a borderless Delete.
    public let danger: UInt32
    /// A destructive button's plate, a shade darker than a plain button's so that its red ink reads on it.
    public let destructivePlate: UInt32
    /// The ink on a destructive button's plate.
    public let destructiveInk: UInt32
    /// The chosen chip of a choice, under a chip's white ink.
    public let selectedChip: UInt32
    /// The line under a bar and under a section's header; nil where the skin draws none.
    public let line: UInt32?

    /// How much of a well's ink a text field's prompt has, in both skins. A prompt is a hint that goes when something
    /// is typed, and must look unlike what is typed: it reads at 3 to 1, as large text must, not at 4.5 to 1.
    public static let promptOpacity = 0.65
    /// What a prompt must read at in its well.
    public static let promptContrast = 3.0

    /// Pathfinder's, on parchment: the mock-ups' oxblood, a shade darker where it is ink.
    public static let parchment = PaintedPalette(danger: 0x8F1A0B, destructivePlate: 0x6A5C4A,
                                                 destructiveInk: 0xFFD9CF, selectedChip: 0x922B13, line: nil)

    /// Starfinder's, on dark glass, with the cyan line of its bars.
    public static let starship = PaintedPalette(danger: 0xFF7A66, destructivePlate: 0x454C53,
                                                destructiveInk: 0xFFB3A6, selectedChip: 0x10708F, line: 0x28B0D6)
}
