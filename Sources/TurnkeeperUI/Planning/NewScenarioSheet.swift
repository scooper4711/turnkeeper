import OrganizedPlay
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// Asks for a scenario's name and, in Society play, its difficulty scheme. A Society scenario's name is looked up
/// on Warhorn as it is typed (R12). A name typed over after picking a match drops the match, so its code can't
/// come with a different name. Painted in the campaign's skin (R11.7).
struct NewScenarioSheet: View {
    let campaign: Campaign
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var scheme = VariantScheme.easierBaseHarder
    @State private var labels = ""
    @State private var picked: PublishedAdventure?

    var body: some View {
        NavigationStack {
            Form {
                PaintedSection {
                    ScenarioNameField(text: $name, prompt: namePrompt, campaign: campaign,
                                      pickedTitle: picked?.title ?? "") { adventure in
                        picked = adventure
                        name = adventure.title
                    }
                    if campaign.allowsDifficultyVariants { variantFields }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("New \(campaign.scenarioTitle)")
            .onChange(of: scheme, initial: true) { labels = scheme.labels.joined(separator: ", ") }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Add", action: add).paintedButton(.primary) }
            }
            .paintedSheet(for: campaign.game)
        }
        .sheetFrame(minWidth: 420, minHeight: 280)
    }

    private var namePrompt: String { campaign.isSociety ? "#7-03: The Sunken Vault" : "Chapter 1" }

    @ViewBuilder
    private var variantFields: some View {
        Picker(selection: $scheme) {
            ForEach(VariantScheme.societyChoices, id: \.self) { Text($0.title).tag($0) }
        } label: {
            Text("Difficulty variants").paintedLabel { $0 }
        }
        .paintedAccent(font: .system)
        PageSkinReader { skin in
            TextField("Variant labels, comma separated", text: $labels,
                      prompt: skin.map { Text("Variant labels, comma separated").paintedPrompt(on: $0) })
                .paintedField()
        }
        Text("The labels can be edited to match the scenario being run.")
            .font(.footnote)
            .quiet()
    }

    private func add() {
        let parsed = labels.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let fallbackName = "New \(campaign.scenarioTitle.lowercased())"
        model.addScenario(to: campaign.id, name: name.isEmpty ? fallbackName : name, labels: parsed,
                          adventure: picked?.title == name ? picked : nil)
        dismiss()
    }
}
