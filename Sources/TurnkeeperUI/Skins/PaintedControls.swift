import ArtPieces
import PaintedSkins
import SwiftUI
import TurnkeeperKit

// The inks and controls of a painted page or sheet (#336, R11.7). The guide is in `PaintedDetail.swift`. Flat, each
// returns what it was given, so a screen reads the same in both styles.

/// The type a control in the accent writes its own text in (`paintedAccent(font:)`).
enum PaintedAccentFont {
    /// The painted rows' type, as a label's: for a menu `Picker` in a row, whose chosen value then reads as a painted
    /// menu's, or an icon-only `Menu`.
    case rows
    /// The type the control has, for one whose label is a row's own text, such as a stepper's or a switch's, or a
    /// `Picker` whose choice is set apart from its label.
    case system
}

/// What a painted button is for.
enum PaintedButtonKind {
    /// Any button: the skin's plate.
    case plain
    /// The one main action of a sheet or a form.
    case primary
    /// Deleting or leaving something: a darker plate with red ink.
    case destructive
}

extension View {
    /// A row's label on a face: the face's accent, in the painted rows' type. Flat, as it is.
    func paintedLabel() -> some View {
        paintedLabel { $0 }
    }

    /// A row's label as `paintedLabel()`, where Flat styles it itself:
    /// `.paintedLabel { $0.font(.caption).foregroundStyle(.secondary) }`.
    func paintedLabel<Flat: View>(@ViewBuilder flat: (Self) -> Flat) -> some View {
        PaintedLabel(content: self, flat: flat(self))
    }

    /// A row's value on a face, in the face's full ink: a form grays a value, and half an ink isn't readable.
    func paintedValue() -> some View {
        skinInk(.primary) { $0 }
    }

    /// A control the system tints, in the face's accent: the system's blue doesn't read on every face. A menu
    /// `Picker` in a row (its label a `Text(…).paintedLabel()`), an icon-only `Menu`, a stepper, a switch or an icon
    /// button. `font` says whether it also takes the painted rows' type. Flat, as it is.
    func paintedAccent(font: PaintedAccentFont = .rows) -> some View {
        modifier(PaintedAccent(font: font))
    }

    /// A text field in the skin's well: paper inset in Parchment, dark glass in Starship. The well reaches a little
    /// past the field and takes no room. Flat, as it is.
    func paintedField() -> some View {
        modifier(PaintedField())
    }

    /// A `Menu` with a text label, as accent text with a chevron and no bezel, on the Mac too. Flat, as it is.
    func paintedMenu() -> some View {
        modifier(PaintedMenu())
    }

    /// A button on the skin's plate. Flat, as it is, with the style its row gives it.
    func paintedButton(_ kind: PaintedButtonKind = .plain) -> some View {
        modifier(PaintedButton(kind: kind))
    }

    /// A destructive control straight on a section's face, such as a row's remove icon: the skin's red that reads
    /// there, where the system's doesn't. Flat, as it is.
    func paintedDanger() -> some View {
        modifier(PaintedDanger())
    }
}

extension Text {
    /// A text field's prompt in a painted well, where the system's gray is too faint: the well's quiet ink at full
    /// strength, which reads at 4.5 to 1 as all text on paint must (R11.5), and italic, which tells it from what
    /// is typed. A field with a hidden label has only its prompt for a name. `skin` is the field's own
    /// `@PageSkin`. Flat, as it is.
    func paintedPrompt(on skin: Skin?) -> Text {
        guard let ink = skin?.face(.field)?.ink else { return self }
        return foregroundStyle(ink.secondary.color).italic()
    }
}

/// A row with a label and a value nobody types: "Org Play ID, 123456". Painted, the label in the accent and the
/// value in full ink, read as one element with both, as the system's own row is. Flat, `LabeledContent` itself.
struct PaintedLabeledValue: View {
    let title: String
    let value: String
    @PageSkin private var skin

    init(_ title: String, value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        if skin == nil {
            LabeledContent(title, value: value)
        } else {
            LabeledContent {
                Text(value).paintedValue()
            } label: {
                Text(title).paintedLabel()
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// A level in the skin's number box, as a level menu shows it. The box reaches past the number and takes no room
/// above or below it.
struct PaintedLevelBox: View {
    let level: Int

    var body: some View {
        Text("\(level)")
            .font(PaintedType.label)
            .monospacedDigit()
            .frame(minWidth: 16)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .skinNumberBox { $0 }
            .padding(.vertical, -3)
    }
}

private struct PaintedLabel<Content: View, Flat: View>: View {
    let content: Content
    let flat: Flat
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    var body: some View {
        if skin != nil, let ink {
            content.font(PaintedType.label).foregroundStyle(ink.accent.color)
        } else {
            flat
        }
    }
}

private struct PaintedAccent: ViewModifier {
    let font: PaintedAccentFont
    @PageSkin private var skin
    @Environment(\.skinInk) private var ink

    func body(content: Content) -> some View {
        if skin != nil, let ink {
            switch font {
            case .rows: content.font(PaintedType.label).tint(ink.accent.color)
            case .system: content.tint(ink.accent.color)
            }
        } else {
            content
        }
    }
}

private struct PaintedField: ViewModifier {
    /// How far the well reaches past the field: less than half the room between two fields of a row.
    private static let reach = EdgeInsets(top: 3, leading: 5, bottom: 3, trailing: 5)
    private static let pulledBack = EdgeInsets(top: -3, leading: -5, bottom: -3, trailing: -5)
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin?.face(.field) == nil {
            content
        } else {
            content.padding(Self.reach).skinFace(.field) { $0 }.padding(Self.pulledBack)
        }
    }
}

private struct PaintedMenu: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if skin == nil {
            content
        } else {
            content.menuStyle(.button).buttonStyle(PaintedMenuStyle())
        }
    }
}

/// A menu's label as it is, in the accent of the face it is on. The Mac's own arrow goes with its bezel, so the
/// chevron is drawn here; on iOS the label brings its own (`MenuChevron`).
private struct PaintedMenuStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PaintedMenuLabel(configuration: configuration)
    }
}

private struct PaintedMenuLabel: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.skinInk) private var ink
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 4) {
            configuration.label
            #if os(macOS)
            Image(systemName: "chevron.down").imageScale(.small).accessibilityHidden(true)
            #endif
        }
        .font(PaintedType.label)
        .foregroundStyle(ink?.accent.color ?? .accentColor)
        .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.5)
        .contentShape(Rectangle())
    }
}

private struct PaintedButton: ViewModifier {
    let kind: PaintedButtonKind
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            switch kind {
            case .plain: content.skinButton(.plain) { $0 }
            case .primary: content.skinButton(.primary) { $0 }
            case .destructive: content.buttonStyle(DestructivePlateStyle(palette: palette))
            }
        } else {
            content
        }
    }
}

/// The kit's plate in a darker shade, with the label in red ink: a plate's own ink is white. The button underneath
/// stays the kit's painted one, so its size, its pressed and disabled looks and its outline are the same. It is a
/// second `Button` made inside the style: if a UI test stops finding such a button by its identifier, look here
/// first.
private struct DestructivePlateStyle: PrimitiveButtonStyle {
    let palette: PaintedPalette

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label.foregroundStyle(HexColor(palette.destructiveInk).color)
        }
        .skinButton(.tinted(HexColor(palette.destructivePlate))) { $0 }
    }
}

private struct PaintedDanger: ViewModifier {
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            content.buttonStyle(DangerInkStyle(ink: HexColor(palette.danger).color))
        } else {
            content
        }
    }
}

/// A borderless button whose label is in the given ink: a destructive button's own red comes from its style, which
/// a foreground style set outside the button doesn't reach. A second `Button` inside a style, as
/// `DestructivePlateStyle` is.
private struct DangerInkStyle: PrimitiveButtonStyle {
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label.foregroundStyle(ink)
        }
        .buttonStyle(.borderless)
    }
}
