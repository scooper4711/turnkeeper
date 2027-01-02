import Bestiary
import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The fight as the players see it: the initiative order on one half, the acting combatant's art on the other.
/// Enemies show how hurt they look; nothing shows a stat block or a number. With `select`, a tap on a strip
/// reports it, as on a device following the fight, where it shows that combatant's art.
struct PlayerScreenLayout<Art: View>: View {
    let lines: [PlayerScreenLine]
    var select: ((PlayerScreenLine) -> Void)?
    /// Whether the order scrolls. A picture of the screen can't draw a scroll view, so it lays the order out whole.
    var scrolls = true
    @ViewBuilder let art: () -> Art

    var body: some View {
        PlayerScreenHalves {
            PlayerOrder(lines: lines, select: select, scrolls: scrolls)
        } second: {
            art()
        }
    }
}

/// A player screen's two halves: side by side when it is wider than tall, else one above the other.
struct PlayerScreenHalves<First: View, Second: View>: View {
    @ViewBuilder let first: () -> First
    @ViewBuilder let second: () -> Second

    var body: some View {
        GeometryReader { geometry in
            // On an iPhone the margins and the gap give way to what the halves show.
            let spacing: CGFloat = min(geometry.size.width, geometry.size.height) < 500 ? 12 : 32
            let layout = geometry.size.width >= geometry.size.height
                ? AnyLayout(HStackLayout(spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))
            layout {
                first().frame(maxWidth: .infinity, maxHeight: .infinity)
                second().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(spacing)
        }
    }
}

/// The fight on this device's own player screen, with the art the app has.
struct LocalPlayerScreen: View {
    let fight: PlayerScreenFight
    @Environment(AppModel.self) private var model

    var body: some View {
        PlayerScreenLayout(lines: fight.lines) {
            if let entry = model.entry(fight.activeKey) {
                CreatureCardBack(entry: entry, name: fight.activeName).id(fight.activeKey).transition(.opacity)
            }
        }
    }
}

/// The order alone, laid out whole: for a picture of the player screen, which can't draw a scroll view.
struct PlayerScreenOrder: View {
    let lines: [PlayerScreenLine]

    var body: some View {
        PlayerOrder(lines: lines, select: nil, scrolls: false)
    }
}

/// The initiative order, top to bottom, the acting strip outlined and delaying strips shifted right, as on the
/// GM's ladder.
private struct PlayerOrder: View {
    let lines: [PlayerScreenLine]
    let select: ((PlayerScreenLine) -> Void)?
    let scrolls: Bool

    var body: some View {
        Group {
            if scrolls {
                ScrollView { strips }.scrollIndicators(.hidden)
            } else {
                strips
            }
        }
        .animation(.easeInOut, value: lines)
    }

    private var strips: some View {
        VStack(spacing: 8) {
            ForEach(lines) { line in
                strip(line)
                    .grayscale(line.isDead ? 1 : 0)
                    .opacity(line.isDead ? 0.5 : line.isDelaying ? 0.7 : 1)
                    .padding(.leading, line.isDelaying ? 32 : 0)
            }
        }
    }

    @ViewBuilder
    private func strip(_ line: PlayerScreenLine) -> some View {
        if let select {
            Button { select(line) } label: { PlayerStrip(line: line) }
                .buttonStyle(.plain)
                .accessibilityHint("Shows its art")
        } else {
            PlayerStrip(line: line)
        }
    }
}

/// One strip of the order, drawn as the board draws its own (`MagnetTile`): the skin's plate in the side's tint
/// when Painted, the magnet's color when Flat (R4.14.1).
private struct PlayerStrip: View {
    let line: PlayerScreenLine
    @Environment(\.skin) private var skin

    private var slot: SkinSlot { line.isActive ? .stripCurrent : .strip }
    private var ink: SkinInk? { skin.face(slot)?.ink(skin.stripTint(line.magnet)) }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: line.isDelaying ? "hourglass" : "arrowtriangle.right.fill")
                .foregroundStyle(ink?.accent.color ?? .yellow)
                .opacity(line.isActive || line.isDelaying ? 1 : 0)
            VStack(alignment: .leading, spacing: 6) {
                Text(line.name).modifier(PlateNameStyle(flat: .title2.bold())).lineLimit(1).minimumScaleFactor(0.6)
                if !line.conditions.isEmpty { ConditionChipRow(conditions: line.conditions, font: .callout.bold()) }
            }
            Spacer(minLength: 8)
            if let health = line.health { HealthChip(health: health) }
        }
        .foregroundStyle(ink?.primary.color ?? .white)
        .padding(.vertical, 12)
        .padding(.horizontal, 16 + skin.plateInset)
        .skinFace(slot, tint: skin.stripTint(line.magnet)) {
            $0.background(line.magnet.color, in: RoundedRectangle(cornerRadius: 10))
        }
        .overlay {
            // A painted strip shows that it is acting by its face.
            if line.isActive, skin.id == .flat { RoundedRectangle(cornerRadius: 10).stroke(.yellow, lineWidth: 4) }
        }
        // The painted plate takes no taps, so on a following device the whole strip is made the place to tap.
        .contentShape(Rectangle())
    }
}

/// How hurt an enemy looks: in the skin's number box when Painted, a colored capsule when Flat.
private struct HealthChip: View {
    let health: HealthEstimate

    var body: some View {
        Text(health.label)
            .font(.headline)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .skinNumberBox {
                $0.background(health.color, in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.5)) }
            }
    }
}

extension HealthEstimate {
    /// Green when unharmed, through yellow and orange, to black when down.
    var color: Color {
        switch self {
        case .unharmed: Color(hex: 0x1F6E3A)
        case .healthy: Color(hex: 0x5B8A2E)
        case .injured: Color(hex: 0xA07A12)
        case .bloodied: Color(hex: 0xB35A12)
        case .nearDeath: Color(hex: 0x8E1B1B)
        case .down: .black
        }
    }
}
