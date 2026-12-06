import Bestiary
import TurnkeeperKit
import SwiftUI

/// Searches and filters the bestiary and adds creatures to an encounter. Stays open so several can be added.
struct BestiaryBrowser: View {
    let game: Game
    let partyLevel: Int?
    let add: (String) -> Void
    /// On the board, the side the creatures added join on; the planner sets it on each creature instead.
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

    @State private var added: [String: Int] = [:]
    @State private var previewKey: String?

    var body: some View {
        NavigationStack {
            let custom = customCreatures
            let results = filter.results(in: custom.map(customEntry) + model.bestiary.index.entries,
                                         defaultGame: game, custom: CustomListing(custom))
            List {
                if let joiningSide {
                    Section {
                        Picker("Joins as", selection: joiningSide) {
                            Text("Enemy").tag(Side.enemy)
                            Text("Ally").tag(Side.ally)
                        }
                        .pickerStyle(.segmented)
                    }
                }
                Section { FilterControls(filter: $filter, partyLevel: partyLevel, sources: sources) }
                Section("\(results.count) found") {
                    BestiarySearchField(text: $filter.text)
                    ForEach(results.prefix(400)) { entry in
                        BestiaryRow(entry: entry, partyLevel: partyLevel, addedCount: added[entry.key] ?? 0) {
                            add(entry.key)
                            added[entry.key, default: 0] += 1
                        } preview: {
                            previewKey = entry.key
                        }
                    }
                }
            }
            .navigationTitle("Bestiary")
            .toolbar { ToolbarItem(placement: .confirmationAction) { LastingDoneButton { dismiss() } } }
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

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Name or trait", text: $text)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .focused($isFocused)
            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
        }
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
        Picker("Kind", selection: $filter.kind) {
            ForEach(BestiaryFilter.KindChoice.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        LevelRangeRow(filter: $filter, partyLevel: partyLevel)
        if partyLevel != nil {
            Button("Party Range", systemImage: "arrow.uturn.backward") { filter.useLevels(around: partyLevel) }
        }
        Picker("Rarity", selection: $filter.rarity) {
            ForEach(["any", "common", "uncommon", "rare", "unique"], id: \.self) { Text($0.capitalized).tag($0) }
        }
        Picker("Source", selection: $filter.source) {
            Text("Any").tag("any")
            Text("Custom Creatures").tag(BestiaryFilter.customSource)
            ForEach(sources, id: \.self) { Text($0).tag($0) }
        }
    }
}

/// The level range as Field Guide sets it: one row, a menu for each end, the levels an end can't take grayed out.
private struct LevelRangeRow: View {
    @Binding var filter: BestiaryFilter
    let partyLevel: Int?

    var body: some View {
        HStack {
            Text("Level")
            Spacer()
            LevelMenu(title: "Lowest Level", value: $filter.minimumLevel, allowed: filter.lowestLevelChoices,
                      partyLevel: partyLevel)
            Text("–")
            LevelMenu(title: "Highest Level", value: $filter.maximumLevel, allowed: filter.highestLevelChoices,
                      partyLevel: partyLevel)
        }
    }
}

/// One end of the level range: a menu of every level, with each one's distance from the party's.
private struct LevelMenu: View {
    let title: String
    @Binding var value: Int
    let allowed: ClosedRange<Int>
    let partyLevel: Int?

    var body: some View {
        Menu {
            ForEach(Array(BestiaryFilter.levels), id: \.self) { level in
                Button { value = level } label: {
                    let text = BestiaryFilter.title(of: level, partyLevel: partyLevel)
                    if level == value { Label(text, systemImage: "checkmark") } else { Text(text) }
                }
                .disabled(!allowed.contains(level))
            }
        } label: {
            HStack(spacing: 4) {
                Text(BestiaryFilter.title(of: value, partyLevel: partyLevel)).monospacedDigit().lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).opacity(0.7)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.quaternary, in: Capsule())
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(title)
        .accessibilityValue(BestiaryFilter.title(of: value, partyLevel: partyLevel))
    }
}

private struct BestiaryRow: View {
    let entry: BestiaryIndexEntry
    let partyLevel: Int?
    let addedCount: Int
    let add: () -> Void
    let preview: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            ArtImage(path: (model.entry(entry.key) ?? entry).art.thumbnail, size: 48, shape: .circle, alignment: .top)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if addedCount > 0 { Text("+\(addedCount)").font(.caption.bold()).foregroundStyle(.green) }
            Button("Card", systemImage: "rectangle.portrait", action: preview).labelStyle(.iconOnly)
            Button("Add", systemImage: "plus.circle.fill", action: add).labelStyle(.iconOnly).font(.title2)
        }
        .buttonStyle(.borderless)
    }

    private var subtitle: String {
        var parts = ["\(entry.kind == .hazard ? "Hazard" : "Creature") \(entry.level)"]
        if let partyLevel {
            let budget = EncounterBudget(partyLevel: partyLevel, partySize: 4)
            parts.append("\(budget.experience(forLevel: entry.level)) XP")
        }
        parts.append(entry.traits.traits.prefix(3).joined(separator: ", "))
        parts.append(entry.source.title)
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
