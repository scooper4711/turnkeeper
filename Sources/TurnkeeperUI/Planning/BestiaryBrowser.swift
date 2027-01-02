import Bestiary
import FightRules
import PaintedSkins
import TablesideShared
import TurnkeeperKit
import SwiftUI

/// Searches and filters the bestiary and adds creatures to an encounter. Stays open so several can be added. Painted
/// in the selected campaign's skin on iOS (R11.7): the filters on a face, the results on the skin's row plates. On
/// the Mac it stays the system's, as every `List` does.
struct BestiaryBrowser: View {
    let game: Game
    let partyLevel: Int?
    let add: (String, CreatureTemplate) -> Void
    /// On the board, the side the creatures added join on; the planner sets it on each creature instead, and offers
    /// weak and elite ones.
    var joiningSide: Binding<Side>?
    /// The scenario being planned, whose custom creatures are listed first.
    var scenarioID: UUID?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var filter = BestiaryFilter()
    @State private var hasSetUpFilter = false

    private var sources: [String] {
        let entries = model.bestiary.index.entries.filter { filter.games == .both || $0.game == game }
        return Set(entries.map(\.source.title).filter { !$0.isEmpty }).sorted()
    }
    /// Every custom creature, the scenario's and campaign's first. One without a stat block has no game yet, so it
    /// shows in every campaign's (R4.10).
    private var customCreatures: [CustomCreature] {
        model.library.customCreaturesListed(campaignID: model.selectedCampaign?.id, scenarioID: scenarioID)
    }

    private func customEntry(_ custom: CustomCreature) -> BestiaryIndexEntry {
        var entry = model.entry(custom.key) ?? BestiaryIndexEntry(creature: custom.creature)
        if !custom.hasStatBlock { entry.game = game }
        return entry
    }

    @State private var template = CreatureTemplate.normal
    @State private var added: [String: [CreatureTemplate: Int]] = [:]
    @State private var previewKey: String?

    var body: some View {
        NavigationStack {
            let custom = customCreatures
            let results = filter.results(in: custom.map(customEntry) + model.bestiary.index.entries,
                                         defaultGame: game, custom: CustomListing(custom))
            List {
                if let joiningSide {
                    PaintedSection {
                        Picker("Joins as", selection: joiningSide) {
                            Text("Enemy").tag(Side.enemy)
                            Text("Ally").tag(Side.ally)
                        }
                        .pickerStyle(.segmented)
                        .paintedChoice(joiningSide, options: [PaintedOption(value: Side.enemy, title: "Enemy"),
                                                              PaintedOption(value: Side.ally, title: "Ally")])
                    }
                }
                PaintedSection { FilterControls(filter: $filter, partyLevel: partyLevel, sources: sources) }
                // The results on plates, not on a face: a plain `Section`.
                Section {
                    if joiningSide == nil { TemplatePicker(template: $template) }
                    BestiarySearchField(text: $filter.text)
                    ForEach(results.prefix(400)) { entry in
                        BestiaryRow(entry: entry, partyLevel: partyLevel, template: template,
                                    added: added[entry.key] ?? [:]) {
                            add(entry.key, template)
                            added[entry.key, default: [:]][template, default: 0] += 1
                        } preview: {
                            previewKey = entry.key
                        }
                        .paintedListRow()
                    }
                } header: {
                    Text("\(results.count) found").paintedSectionHeader()
                }
            }
            .navigationTitle("Bestiary")
            .toolbar {
                PaintedBarItem(.confirmationAction) { LastingDoneButton { dismiss() }.paintedButton(.primary) }
            }
            // After the toolbar, so Done is on the skin's plate, and before the card's sheet, which is the card's own.
            // iOS only: a Mac `List` has no section faces, so there the sheet stays the system's.
            #if os(iOS)
            .paintedSheet()
            #endif
            .sheet(item: Binding(get: { previewKey.map(PreviewKey.init) }, set: { previewKey = $0?.id })) { key in
                CreaturePreview(key: key.id)
            }
        }
        .sheetFrame(minWidth: 560, minHeight: 640)
        .onAppear {
            guard !hasSetUpFilter else { return }
            hasSetUpFilter = true
            filter.useLevels(around: partyLevel)
        }
    }
}

/// "Name or trait", directly above the results and below the filters that narrow them.
private struct BestiarySearchField: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool
    @PageSkin private var skin

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").quiet()
            TextField("Name or trait", text: $text, prompt: skin.map { Text("Name or trait").paintedPrompt(on: $0) })
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .focused($isFocused)
            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .quiet()
            }
        }
        .paintedField()
        #if os(macOS)
        .onAppear { isFocused = true }  // On the iPad, the keyboard would cover the results.
        #endif
    }
}

private struct PreviewKey: Identifiable {
    var id: String
}

private struct FilterControls: View {
    @Binding var filter: BestiaryFilter
    let partyLevel: Int?
    /// The books in the games being browsed, alphabetically.
    let sources: [String]

    var body: some View {
        Picker("Games", selection: $filter.games) {
            ForEach(BestiaryFilter.GameChoice.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .paintedChoice($filter.games, options: BestiaryFilter.GameChoice.allCases.map {
            PaintedOption(value: $0, title: $0.rawValue)
        })
        Picker("Kind", selection: $filter.kind) {
            ForEach(BestiaryFilter.KindChoice.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .paintedChoice($filter.kind, options: BestiaryFilter.KindChoice.allCases.map {
            PaintedOption(value: $0, title: $0.rawValue)
        })
        LevelRangeRow(filter: $filter, partyLevel: partyLevel)
        if partyLevel != nil {
            Button("Party Range", systemImage: "arrow.uturn.backward") { filter.useLevels(around: partyLevel) }
                .paintedButton()
        }
        Picker("Rarity", selection: $filter.rarity) {
            ForEach(Self.rarities, id: \.value) { Text($0.title).tag($0.value) }
        }
        .paintedMenuPicker("Rarity", selection: $filter.rarity, options: Self.rarities)
        Picker("Source", selection: $filter.source) {
            ForEach(sourceOptions, id: \.value) { Text($0.title).tag($0.value) }
        }
        .paintedMenuPicker("Source", selection: $filter.source, options: sourceOptions)
    }

    private static let rarities = ["any", "common", "uncommon", "rare", "unique"].map {
        PaintedOption(value: $0, title: $0.capitalized)
    }

    private var sourceOptions: [PaintedOption<String>] {
        [PaintedOption(value: "any", title: "Any"),
         PaintedOption(value: BestiaryFilter.customSource, title: "Custom Creatures")]
            + sources.map { PaintedOption(value: $0, title: $0) }
    }
}

/// The level range as Field Guide sets it: one row, the kit's menu for each end (tabletop-kit#150).
private struct LevelRangeRow: View {
    @Binding var filter: BestiaryFilter
    let partyLevel: Int?

    var body: some View {
        HStack {
            Text("Level").paintedLabel()
            Spacer()
            LevelRangeMenus(levels: BestiaryFilter.levels, lowest: $filter.minimumLevel,
                            highest: $filter.maximumLevel) { BestiaryFilter.title(of: $0, partyLevel: partyLevel) }
        }
    }
}

private struct BestiaryRow: View {
    let entry: BestiaryIndexEntry
    let partyLevel: Int?
    /// What Add adds; the level and XP shown are its.
    let template: CreatureTemplate
    let added: [CreatureTemplate: Int]
    let add: () -> Void
    let preview: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            ArtImage(path: (model.entry(entry.key) ?? entry).art.picture, size: 48, shape: .circle, alignment: .top)
                .paintedPortrait()
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.headline)
                Text(subtitle).font(.caption).quiet().lineLimit(1)
            }
            Spacer()
            if !added.isEmpty { Text(addedText).font(.caption.bold()).foregroundStyle(.green) }
            Button("Card", systemImage: "rectangle.portrait", action: preview).labelStyle(.iconOnly)
            Button(template == .normal ? "Add" : "Add \(template.rawValue.capitalized)",
                   systemImage: "plus.circle.fill", action: add)
                .labelStyle(.iconOnly).font(.title2)
                .accessibilityIdentifier("addCreature.\(entry.name)")
        }
        .buttonStyle(.borderless)
        .paintedAccent(font: .system)
    }

    /// Such as "+2, +1 elite".
    private var addedText: String {
        [CreatureTemplate.normal, .weak, .elite].compactMap { template in
            added[template].map { template == .normal ? "+\($0)" : "+\($0) \(template.rawValue)" }
        }.joined(separator: ", ")
    }

    private var subtitle: String {
        let level = template.level(base: entry.level)
        var parts = ["\(entry.kind == .hazard ? "Hazard" : "Creature") \(level)"]
        if let partyLevel {
            let budget = EncounterBudget(partyLevel: partyLevel, partySize: 4)
            parts.append("\(budget.experience(forLevel: level)) XP")
        }
        parts.append(entry.traits.traits.prefix(3).joined(separator: ", "))
        parts.append(entry.source.title)
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
