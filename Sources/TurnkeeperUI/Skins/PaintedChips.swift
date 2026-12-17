import ArtPieces
import PaintedSkins
import SwiftUI
import TurnkeeperKit

// The chips of a painted page or sheet (#336, R11.7): a choice among a few, a date and a time, a step. The guide is
// in `PaintedDetail.swift`. Flat, each shows the system's control it stands for.

/// One thing to choose in a `paintedChoice`, with the words on its chip.
struct PaintedOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String

    var id: Value { value }
}

extension View {
    /// A label as a chip of the skin, lit while it is the chosen one. Flat, as it is: style it there before this.
    func paintedChip(selected isSelected: Bool = false) -> some View {
        modifier(PaintedChip(isSelected: isSelected))
    }

    /// A segmented `Picker` as a row of chips as wide as the picker, the chosen one lit:
    /// `Picker(…).pickerStyle(.segmented).paintedChoice($choice, options: […])`. Each chip is a button named by
    /// its title, selected or not for VoiceOver. Flat, the picker itself; painted, the picker's label isn't shown,
    /// so on the Mac put the choice in a `LabeledContent`.
    func paintedChoice<Value: Hashable>(_ selection: Binding<Value>,
                                        options: [PaintedOption<Value>]) -> some View {
        PaintedChoice(selection: selection, options: options, flat: self)
    }
}

/// A date, a time or both as chips in a labeled row; a tap opens the system's own picker in a popover, drawn as
/// the system draws it. Flat, a `DatePicker` with the same title, selection and components.
struct ChipDatePicker: View {
    let title: LocalizedStringKey
    @Binding var selection: Date
    var components: DatePickerComponents = [.date, .hourAndMinute]
    /// The picker's accessibility identifier; painted, the date chip's, and the time chip's with "Time" after it.
    var identifier = ""
    @PageSkin private var skin
    @State private var opened: Part?

    private enum Part: Hashable {
        case date
        case time
    }

    var body: some View {
        if skin == nil {
            DatePicker(title, selection: $selection, displayedComponents: components)
                .accessibilityIdentifier(identifier)
        } else {
            LabeledContent {
                HStack(spacing: 8) {
                    if components.contains(.date) { chip(.date) }
                    if components.contains(.hourAndMinute) { chip(.time) }
                }
            } label: {
                Text(title).paintedLabel()
            }
        }
    }

    private func chip(_ part: Part) -> some View {
        Button(words(of: part)) { opened = part }
            .buttonStyle(ChipButtonStyle(isSelected: false, fills: false))
            .accessibilityLabel(part == .date ? "Date" : "Time")
            .accessibilityValue(words(of: part))
            .accessibilityIdentifier(part == .date ? identifier : identifier + "Time")
            .popover(isPresented: isOpen(part)) { picker(for: part) }
    }

    /// The system's picker for one part, outside the skin: its calendar and wheels are the system's.
    private func picker(for part: Part) -> some View {
        Group {
            if part == .date {
                DatePicker(title, selection: $selection, displayedComponents: .date).datePickerStyle(.graphical)
                    #if os(iOS)
                    // A popover proposes no width, and the calendar then shrinks to one weekday's column. The Mac's has
                    // a fixed size.
                    .frame(minWidth: 320)
                    #endif
            } else {
                DatePicker(title, selection: $selection, displayedComponents: .hourAndMinute)
                    #if os(iOS)
                    .datePickerStyle(.wheel)
                    #endif
            }
        }
        .labelsHidden()
        .padding()
        .presentationCompactAdaptation(.popover)
        .systemLook()
    }

    private func words(of part: Part) -> String {
        part == .date ? selection.formatted(date: .abbreviated, time: .omitted)
                      : selection.formatted(date: .omitted, time: .shortened)
    }

    private func isOpen(_ part: Part) -> Binding<Bool> {
        Binding(get: { opened == part }, set: { isShown in if !isShown, opened == part { opened = nil } })
    }
}

private struct PaintedChip: ViewModifier {
    let isSelected: Bool
    @PageSkin private var skin

    func body(content: Content) -> some View {
        if let palette = skin?.palette {
            content
                .font(PaintedType.chip)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .skinChip(isSelected ? .color(HexColor(palette.selectedChip)) : .standard) { $0 }
        } else {
            content
        }
    }
}

private struct PaintedChoice<Value: Hashable, Flat: View>: View {
    @Binding var selection: Value
    let options: [PaintedOption<Value>]
    let flat: Flat
    @PageSkin private var skin

    var body: some View {
        if skin == nil {
            flat
        } else {
            HStack(spacing: 8) {
                ForEach(options) { option in
                    Button(option.title) { selection = option.value }
                        .buttonStyle(ChipButtonStyle(isSelected: option.value == selection, fills: true))
                        .accessibilityAddTraits(option.value == selection ? .isSelected : [])
                }
            }
        }
    }
}

/// A button that is a chip: as wide as its words, or sharing the row's width as a segment does. Darker while
/// pressed and fainter while disabled.
private struct ChipButtonStyle: ButtonStyle {
    let isSelected: Bool
    let fills: Bool

    func makeBody(configuration: Configuration) -> some View {
        ChipButtonLabel(configuration: configuration, isSelected: isSelected, fills: fills)
    }
}

private struct ChipButtonLabel: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    let fills: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .frame(maxWidth: fills ? .infinity : nil)
            .paintedChip(selected: isSelected)
            .brightness(configuration.isPressed ? -0.12 : 0)
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Rectangle())
    }
}
