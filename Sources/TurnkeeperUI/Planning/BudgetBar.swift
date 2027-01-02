import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The XP total against the threat tiers, with the threat label: the encounter budget at a glance. Painted, the bar
/// is the skin's gauge with the tiers as ticks, its fill the warning one from Severe on, and the label in the face's
/// accent, where the threat's own color wouldn't read.
struct BudgetBar: View {
    let experience: Int
    let budget: EncounterBudget
    @PageSkin private var skin

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(experience) XP").font(.headline.monospacedDigit())
                Spacer()
                threatLabel
            }
            SkinGauge(value: Double(experience), total: maximum, look: gaugeLook) { bar }
                .frame(height: 10)
            HStack(spacing: 0) {
                ForEach(ThreatLevel.allCases, id: \.self) { threat in
                    Text("\(threat.rawValue.capitalized) \(budget.budget(for: threat))")
                        .font(.caption2)
                        .quiet()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var threatLabel: some View {
        if skin == nil {
            Text(label).font(.headline).foregroundStyle(color)
        } else {
            Text(label).font(PaintedType.header).skinInk(.accent) { $0 }
        }
    }

    /// The tiers above Trivial as ticks, and the warning fill from Severe on.
    private var gaugeLook: SkinGaugeLook {
        let isAlarming = budget.threat(forExperience: experience) >= .severe
        let marks = ThreatLevel.allCases.dropFirst().map { Double(fraction(budget.budget(for: $0))) }
        return SkinGaugeLook(isAlarming: isAlarming, marks: marks)
    }

    private var bar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(color.gradient)
                    .frame(width: geometry.size.width * fraction(experience))
                ForEach(ThreatLevel.allCases.dropFirst(), id: \.self) { threat in
                    Rectangle().fill(.secondary).frame(width: 1)
                        .offset(x: geometry.size.width * fraction(budget.budget(for: threat)))
                }
            }
        }
    }

    private var maximum: Double { Double(budget.budget(for: .extreme)) * 1.25 }

    private func fraction(_ value: Int) -> CGFloat {
        CGFloat(min(Double(value) / maximum, 1))
    }

    private var label: String {
        budget.isBeyondExtreme(experience: experience)
            ? "Beyond extreme" : budget.threat(forExperience: experience).rawValue.capitalized
    }

    /// The threat's color near its budget, shading into the next one's around the halfway point between two.
    private var color: Color {
        if budget.isBeyondExtreme(experience: experience) { return .purple }
        let shade = budget.shade(forExperience: experience)
        let lower = Self.colors[Int(shade)]
        return lower.mix(with: Self.colors[Int(shade.rounded(.up))], by: shade - shade.rounded(.down))
    }

    /// The colors of `ThreatLevel.allCases`, in their order.
    private static let colors: [Color] = [.gray, .green, .yellow, .orange, .red]
}
