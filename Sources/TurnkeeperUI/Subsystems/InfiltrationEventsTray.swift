import TurnkeeperKit
import SwiftUI

/// The plan's complications and opportunities not in play, each with its trigger, for the GM to bring up when the
/// story says so; and a new one, made on the spot.
struct InfiltrationEventsTray: View {
    let controller: SubsystemController
    @State private var isOpen = false
    @State private var newEvent: SubsystemTarget?
    @Environment(\.boardTheme) private var theme

    var body: some View {
        DisclosureGroup(isExpanded: $isOpen) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(controller.run.waitingEvents) { row($0) }
                HStack {
                    Button("New Complication…", systemImage: "exclamationmark.triangle") {
                        newEvent = SubsystemPlan.newEvent(.complication)
                    }
                    Button("New Opportunity…", systemImage: "sparkles") {
                        newEvent = SubsystemPlan.newEvent(.opportunity)
                    }
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 8)
        } label: {
            Text("Complications and Opportunities").font(.custom(theme.titleFont, size: 20, relativeTo: .title3))
                .foregroundStyle(.white)
                .accessibilityIdentifier("events")
        }
        .sheet(item: $newEvent) { event in
            SubsystemTargetEditor(kind: .infiltration, target: event, objectives: controller.run.plan.objectives,
                                  save: bringUpNew)
        }
    }

    /// A complication or opportunity made on the spot joins the run's plan, in play at once.
    private func bringUpNew(_ saved: SubsystemTarget) {
        controller.change { run in
            run.plan.setTarget(saved)
            guard let id = run.plan.targets.last?.id else { return }
            run.bringUp(id)
            // Like the planned ones, which are all shown from the start.
            run.revealed.append(id)
        }
    }

    private func row(_ event: SubsystemTarget) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(event.name).font(.headline)
                Text(caption(event)).font(.caption).foregroundStyle(theme.secondaryInk)
            }
            Spacer()
            Button(event.infiltrationRole == .complication ? "Trigger" : "Open") {
                controller.change { $0.bringUp(event.id) }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("bringUp.\(event.name)")
        }
        .subsystemCard()
    }

    /// "Complication · The PCs reach 5 Awareness Points", and "done" once it has been dealt with.
    private func caption(_ event: SubsystemTarget) -> String {
        let trigger = event.infiltration?.trigger ?? ""
        let done = controller.run.resolved.contains(event.id) ? " · Dealt with" : ""
        return event.infiltrationRole.title + (trigger.isEmpty ? "" : " · \(trigger)") + done
    }
}
