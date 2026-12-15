import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// The first section of a scenario's page: its cover, name (with the matches from Warhorn), levels, variants and
/// notes (R12.4.1). On a wide page the cover stands at the left of the fields; on a narrow one, above them.
///
/// It is one row in both arrangements, with dividers of its own, and only the layout around the cover and the
/// fields changes. Rows of the Form's own would be rebuilt when the arrangement changes, and it changes while the
/// GM types: a new code in the name drops the cover, and a field rebuilt then loses the keyboard.
struct ScenarioDetailsSection: View {
    /// The page's width from which the cover stands beside the fields.
    static let wideWidth: CGFloat = 560

    let scenario: Scenario
    let isWide: Bool
    @Environment(AppModel.self) private var model
    @PageSkin private var skin

    var body: some View {
        PaintedSection {
            arrangement {
                if let cover = current.coverURL {
                    // Beside the fields it has a box of its own: covers are upright, and the fields stay where
                    // they are while it loads.
                    CoverImage(url: cover, height: isBeside ? 200 : 160)
                        .frame(minWidth: isBeside ? 150 : 0, maxWidth: isBeside ? 150 : .infinity)
                }
                fieldsColumn
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(isBeside ? "scenarioCoverBeside" : "scenarioDetails")
        }
    }

    /// Whether the cover stands at the fields' left: there is one, and the page has the room.
    private var isBeside: Bool { isWide && current.coverURL != nil }

    private var arrangement: AnyLayout {
        isBeside ? AnyLayout(HStackLayout(alignment: .top, spacing: 16)) : AnyLayout(VStackLayout(spacing: 8))
    }

    /// The fields, with the dividers the Form draws between rows.
    private var fieldsColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            nameField
            Divider()
            levelsField
            Divider()
            if isSociety {
                variantsRow
                Divider()
            }
            notesField
        }
    }

    private var nameField: some View {
        ScenarioNameField(text: nameBinding, campaign: model.campaign(scenario.campaignID)) { adventure in
            update { $0.apply(adventure) }
        }
        .id(scenario.id)
    }

    /// Empty, a Society scenario is played at its game's assumed levels, which the prompt shows (R3.2a2).
    private var levelsField: some View {
        TextField("Levels", text: binding(\.levelRange),
                  prompt: Text(model.library.levelRangePrompt(of: current)).paintedPrompt(on: skin))
            .fieldLabel("Levels")
    }

    private var notesField: some View {
        // Flat has no prompt of its own here: iOS shows the title in its gray, which a well makes too faint.
        TextField("Notes", text: binding(\.notes), prompt: skin.map { Text("Notes").paintedPrompt(on: $0) },
                  axis: .vertical)
            .lineLimit(3...8)
            .fieldLabel("Notes", stacked: true)
    }

    private var variantsRow: some View {
        HStack(spacing: skin == nil ? nil : PaintedSpacing.besideWell) {
            TextField("Variants, comma separated", text: labelsBinding,
                      prompt: skin.map { Text("Variants, comma separated").paintedPrompt(on: $0) })
                .fieldLabel("Variants")
            Menu {
                ForEach(VariantScheme.societyChoices, id: \.self) { scheme in
                    Button(scheme.title) { update { $0.variantLabels = scheme.labels } }
                }
            } label: {
                presetsLabel
            }
            .paintedMenu()
            .fixedSize()
            .accessibilityLabel("Presets")
        }
    }

    /// Painted, the menu's words with the chevron a painted menu shows on iOS; Flat, the words as before.
    @ViewBuilder private var presetsLabel: some View {
        if skin == nil {
            Text("Presets")
        } else {
            HStack(spacing: 4) {
                Text("Presets")
                MenuChevron()
            }
        }
    }

    private var isSociety: Bool { model.isSociety(scenario.campaignID) }

    private var current: Scenario { model.scenario(scenario.id) ?? scenario }

    /// The name, which drops the cover when its code changes.
    private var nameBinding: Binding<String> {
        Binding(get: { current.name }, set: { name in update { $0.rename(to: name) } })
    }

    private func update(_ change: (inout Scenario) -> Void) {
        var edited = current
        change(&edited)
        model.library.save(edited)
    }

    private func binding(_ path: WritableKeyPath<Scenario, String>) -> Binding<String> {
        Binding(get: { current[keyPath: path] },
                set: { value in update { $0[keyPath: path] = value } })
    }

    private var labelsBinding: Binding<String> {
        Binding(get: { scenario.variantLabels.joined(separator: ", ") },
                set: { text in
                    let labels = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    update { $0.variantLabels = labels.filter { !$0.isEmpty } }
                })
    }
}
