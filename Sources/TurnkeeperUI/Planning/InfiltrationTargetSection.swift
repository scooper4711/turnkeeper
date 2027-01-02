import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// What an infiltration target is: an obstacle of an objective, a complication or an opportunity, with who overcomes
/// it, and when a complication or opportunity comes up.
struct InfiltrationTargetSection: View {
    @Binding var target: SubsystemTarget
    let objectives: [Objective]
    @PageSkin private var skin

    private var role: InfiltrationDetails.Role { target.infiltrationRole }

    var body: some View {
        PaintedSection {
            Picker("Kind", selection: roleBinding) {
                Text("Obstacle").tag(InfiltrationDetails.Role.obstacle)
                Text("Complication").tag(InfiltrationDetails.Role.complication)
                Text("Opportunity").tag(InfiltrationDetails.Role.opportunity)
            }
            .pickerStyle(.segmented)
            .paintedLabeledChoice("Kind", roleBinding, options: Self.roles)
            if role == .obstacle {
                Picker("Objective", selection: binding(\.objectiveID)) {
                    Text("None").tag(UUID?.none)
                    ForEach(objectives) { Text($0.name).tag(Optional($0.id)) }
                }
                .paintedMenuPicker("Objective", selection: binding(\.objectiveID), options: objectiveOptions)
            } else {
                TextField("Trigger", text: binding(\.trigger),
                          prompt: Text("The PCs reach 5 Awareness Points for the first time").paintedPrompt(on: skin),
                          axis: .vertical)
                    .paintedField()
            }
            if role == .opportunity {
                PaintedToggle("Can be taken more than once", isOn: binding(\.isRepeatable))
            } else {
                Picker("Overcome", selection: binding(\.scope)) {
                    Text("By each player").tag(InfiltrationDetails.Scope.individual)
                    Text("By the group").tag(InfiltrationDetails.Scope.group)
                }
                .pickerStyle(.segmented)
                .paintedLabeledChoice("Overcome", binding(\.scope), options: Self.scopes)
            }
        } footer: {
            Text(footer)
        }
    }

    private static let roles = [InfiltrationDetails.Role.obstacle, .complication, .opportunity].map {
        PaintedOption(value: $0, title: $0.title)
    }

    private static let scopes = [
        PaintedOption(value: InfiltrationDetails.Scope.individual, title: "By each player"),
        PaintedOption(value: InfiltrationDetails.Scope.group, title: "By the group")
    ]

    private var objectiveOptions: [PaintedOption<UUID?>] {
        [PaintedOption(value: nil, title: "None")] + objectives.map { PaintedOption(value: $0.id, title: $0.name) }
    }

    private var footer: String {
        switch role {
        case .obstacle:
            "Each player earns their own points on an obstacle they overcome alone; the group pools its points."
        case .complication:
            "Must be overcome first. Without points of its own it is over after any attempt, even a failure; a "
                + "failure still raises Awareness."
        case .opportunity:
            "A benefit, such as a password or a distraction: it gives no points. A once-only one is taken by a "
                + "success."
        }
    }

    /// Changing the kind: an obstacle needs points and an objective; the others belong to no objective.
    private var roleBinding: Binding<InfiltrationDetails.Role> {
        Binding(get: { role }, set: { newRole in
            var details = target.infiltration ?? InfiltrationDetails()
            details.role = newRole
            if newRole == .obstacle {
                details.objectiveID = details.objectiveID ?? objectives.first?.id
                target.goal = target.goal ?? 1
            } else {
                details.objectiveID = nil
            }
            if newRole == .opportunity { target.goal = nil }
            target.infiltration = details
        })
    }

    private func binding<Value>(_ path: WritableKeyPath<InfiltrationDetails, Value>) -> Binding<Value> {
        Binding(get: { (target.infiltration ?? InfiltrationDetails())[keyPath: path] },
                set: { value in
                    var details = target.infiltration ?? InfiltrationDetails()
                    details[keyPath: path] = value
                    target.infiltration = details
                })
    }
}

extension InfiltrationDetails.Role {
    var title: String {
        switch self {
        case .obstacle: "Obstacle"
        case .complication: "Complication"
        case .opportunity: "Opportunity"
        }
    }
}
