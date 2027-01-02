import ArtPieces
import BattleCards
import Bestiary
import FightRules
import TurnkeeperKit
import PaintedSkins
import SwiftUI

/// Small round condition magnets with their values. Tap to open the condition palette.
struct ConditionChips: View {
    let combatant: Combatant
    let edit: () -> Void

    var body: some View {
        Button(action: edit) {
            if combatant.conditions.isEmpty {
                Image(systemName: "plus.circle").font(.caption).opacity(0.6)
            } else {
                ConditionChipRow(conditions: combatant.conditions)
            }
        }
        .buttonStyle(.plain)
        .help("Conditions")
    }
}

/// Conditions as chips that wrap: "Frightened 2", "Off-Guard". The board's strips and the player screen's draw them
/// alike, in the skin's chip when Painted.
struct ConditionChipRow: View {
    let conditions: [AppliedCondition]
    var font: Font = .caption2.bold()

    var body: some View {
        FlowLayout(spacing: 4) {
            ForEach(conditions) { condition in
                Text(ConditionLabel.short(condition))
                    .font(font)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .skinChip(.color(condition.chipHex)) {
                        $0.background(ConditionLabel.color(condition).opacity(0.9), in: Capsule())
                            .overlay { Capsule().strokeBorder(.white.opacity(0.5)) }
                    }
            }
        }
    }
}

/// Long-press or right-click actions on a strip.
struct TileMenu: View {
    let controller: BoardController
    let combatant: Combatant
    @Binding var sheet: BoardSheet?
    @Environment(\.isCompactBoard) private var isCompact

    var body: some View {
        // In setup a tap chooses the strip for its initiative, so its card is here.
        if isCompact {
            Button("Show Card", systemImage: "rectangle.portrait") {
                controller.pinnedID = combatant.id
                sheet = .card
            }
        }
        Button("Conditions…", systemImage: "staroflife") { sheet = .conditions(combatant.id) }
        if combatant.tracksHitPoints {
            Button("Damage or Heal…", systemImage: "heart") { sheet = .hitPoints(combatant.id) }
        }
        Button("Initiative…", systemImage: "number") { sheet = .initiative(combatant.id) }
        Button("Rename…", systemImage: "pencil") { sheet = .rename(combatant.id) }
        if combatant.kind == .creature || combatant.kind == .hazard {
            Picker("Template", selection: templateBinding) {
                Text("Weak").tag(CreatureTemplate.weak)
                Text("Normal").tag(CreatureTemplate.normal)
                Text("Elite").tag(CreatureTemplate.elite)
            }
        }
        if combatant.kind == .creature {
            Picker("Side", selection: sideBinding) {
                Text("Enemy").tag(Side.enemy)
                Text("Ally").tag(Side.ally)
            }
        }
        Divider()
        if controller.state.phase == .active { TurnStatusButtons(controller: controller, combatant: combatant) }
        Button("Move to Bench", systemImage: "chair.lounge") { controller.change { $0.moveToBench(combatant.id) } }
        Button("Remove", systemImage: "trash", role: .destructive) { controller.change { $0.remove(combatant.id) } }
    }

    private var sideBinding: Binding<Side> {
        Binding(get: { combatant.side },
                set: { side in controller.change { $0[combatant.id]?.side = side } })
    }

    private var templateBinding: Binding<CreatureTemplate> {
        Binding(get: { combatant.template },
                set: { template in controller.change { $0.setTemplate(template, for: combatant.id) } })
    }
}

/// The strip menu's actions on a combatant's turns: delaying, dying and death.
private struct TurnStatusButtons: View {
    let controller: BoardController
    let combatant: Combatant

    var body: some View {
        if combatant.isDead {
            Button("Revive (Not Dead)", systemImage: "heart.fill") {
                controller.change { $0.revive(combatant.id) }
            }
        } else {
            delayButton
            Button("Dead", systemImage: "xmark.circle.fill") { controller.change { $0.markDead(combatant.id) } }
        }
        if combatant.isDying {
            Button("Stabilize (End Dying)", systemImage: "heart.text.square") {
                controller.change { $0.stabilize(combatant.id) }
            }
        } else {
            Button("Knocked Out (Dying)", systemImage: "heart.slash") {
                controller.change { $0.knockOut(combatant.id) }
            }
        }
    }

    @ViewBuilder
    private var delayButton: some View {
        if combatant.isDelaying {
            Button("Return from Delay", systemImage: "arrow.uturn.left") {
                controller.change { $0.endDelay(combatant.id) }
            }
        } else {
            Button("Delay", systemImage: "hourglass") { controller.startDelay(combatant.id) }
        }
    }
}

extension AppliedCondition {
    /// The chip's color in a painted skin: `ConditionLabel.color`, black lifted so that its shading shows.
    var chipHex: HexColor {
        switch slug {
        case "frightened", "sickened", "clumsy", "enfeebled", "drained", "stupefied", "off-guard", "fatigued": 0x8E1B1B
        case "slowed", "stunned", "paralyzed", "restrained", "grabbed", "immobilized", "prone": 0x5B2A86
        case "quickened", "hidden", "invisible", "concealed": 0x1F6E3A
        case "dying", "unconscious", "persistent-damage", "doomed", "wounded": 0x2A1418
        default: 0x4A4A4A
        }
    }
}
