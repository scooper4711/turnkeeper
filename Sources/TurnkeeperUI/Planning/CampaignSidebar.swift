import Bestiary
import OrganizedPlay
import PaintedSkins
import TurnkeeperKit
import SwiftUI
import UniformTypeIdentifiers

/// The list of campaigns in the GM's own order (R3.2c), with adding, deleting, importing and exporting, and People
/// under them (R14.13).
struct CampaignSidebar: View {
    @Environment(AppModel.self) private var model
    @State private var renaming: Campaign?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.sidebarItem) {
            ForEach(Game.allCases.filter { !campaigns(of: $0).isEmpty }, id: \.self) { game in
                Section {
                    ForEach(campaigns(of: game)) { campaign in
                        CampaignRow(campaign: campaign)
                            .plannerRow(selected: model.sidebarItem == .campaign(campaign.id))
                            .boardSkin(for: game)
                            .tag(SidebarItem.campaign(campaign.id))
                            .contextMenu { menu(for: campaign) }
                            .accessibilityActions { moveButtons(for: campaign) }
                    }
                    .onMove { move($0, to: $1, of: game) }
                } header: {
                    Text(game.title).gameHeader().boardSkin(for: game)
                }
            }
            if model.offersPeople { peopleSection }
        }
        .neutralSidebar()
        .navigationTitle("Campaigns")
        .toolbar {
            ToolbarItem { Button("Add Campaign", systemImage: "plus") { model.librarySheet = .newCampaign } }
            // The rest share one menu: a narrow sidebar hides toolbar buttons that don't fit, with no sign of them.
            ToolbarItem { moreMenu }
        }
        .sheet(item: $renaming) { campaign in CampaignSheet(campaign: campaign) }
    }

    /// People, under the games: everyone who plays at the GM's Society tables, whatever the game. It wears the
    /// skin of the game last shown, as the list it opens does.
    private var peopleSection: some View {
        Section {
            Label { PlannerName("People") } icon: { Image(systemName: "person.2") }
                .plannerRow(selected: model.isShowingPeople)
                .tag(SidebarItem.people)
                .accessibilityIdentifier("sidebarPeople")
        }
    }

    /// A game's campaigns, under its header.
    private func campaigns(of game: Game) -> [Campaign] {
        model.library.activeCampaigns.filter { $0.game == game }
    }

    /// Importing, creature art, Style and (on the iPad) Accounts and About, in one menu that always fits the
    /// sidebar; the File menu has the same (`LibraryCommands`), and the View menu has Style. Missing art PDFs are
    /// counted on the menu's button and its Creature Art item.
    private var moreMenu: some View {
        let missing = model.artSourcesNeeded.count
        return Menu {
            Button("Import…", systemImage: "square.and.arrow.down") { model.isImportingLibrary = true }
            Button(model.cloudSyncStatusText, systemImage: "icloud") {}.disabled(true)
            Button(missing > 0 ? "Creature Art (\(missing) missing)…" : "Creature Art…",
                   systemImage: "photo.on.rectangle.angled") { model.librarySheet = .creatureArt }
            Divider()
            Button("Share with Players…", systemImage: "dot.radiowaves.left.and.right") {
                model.librarySheet = .shareWithPlayers
            }
            Button("Follow a Table…", systemImage: "person.2.wave.2") { model.librarySheet = .followTable }
            Divider()
            SkinStylePicker(AppSkins.style, isOffered: model.offersStyle)
            // The Mac has Accounts in Settings and About in the app menu.
            #if os(iOS)
            Button("Accounts…", systemImage: "person.crop.circle") { model.librarySheet = .accounts }
            Button("About", systemImage: "info.circle") { model.librarySheet = .about }
            #endif
        } label: {
            Label("More", systemImage: missing > 0 ? "exclamationmark.circle" : "ellipsis.circle")
        }
        .badge(missing)
        .help(missing > 0 ? "Import, sync and creature art: \(missing) art PDFs are missing"
                          : "Import, sync and creature art")
    }

    @ViewBuilder
    private func menu(for campaign: Campaign) -> some View {
        Button("Edit…", systemImage: "pencil") { renaming = campaign }
        Button("Export…", systemImage: "square.and.arrow.up") { model.beginExport(of: nil, in: campaign.id) }
        moveButtons(for: campaign)
        Button("Delete", systemImage: "trash", role: .destructive) { model.deleteCampaign(campaign.id) }
    }

    /// What a drag does, one place at a time, for a menu and for VoiceOver: only the ways the campaign can go.
    @ViewBuilder
    private func moveButtons(for campaign: Campaign) -> some View {
        let (game, ids) = (campaign.game, campaigns(of: campaign.game).map(\.id))
        let index = ids.firstIndex(of: campaign.id) ?? 0
        if index > 0 {
            Button("Move Up", systemImage: "arrow.up") { move([index], to: index - 1, of: game) }
        }
        // As in a list's own move, the place is counted before the campaign leaves its old one.
        if index + 1 < ids.count {
            Button("Move Down", systemImage: "arrow.down") { move([index], to: index + 2, of: game) }
        }
    }

    private func move(_ source: IndexSet, to place: Int, of game: Game) {
        var ids = campaigns(of: game).map(\.id)
        ids.move(fromOffsets: source, toOffset: place)
        model.library.reorderCampaigns(ids, of: game)
    }
}

/// A campaign's name, with a Society event's ID under it.
private struct CampaignRow: View {
    let campaign: Campaign

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                CampaignName(name: campaign.name)
                if campaign.isSociety && !campaign.eventID.isEmpty {
                    Text(campaign.eventID).font(.caption).quiet()
                }
            }
        } icon: {
            CampaignIcon(campaign: campaign)
        }
    }
}

/// Asks for a campaign's name, game and whether it is Society play, for a new campaign or to edit one. Painted in
/// the skin of the campaign it edits, a new one in that of the campaign selected (R11.7).
struct CampaignSheet: View {
    /// The campaign being edited, or nil to add one.
    let campaign: Campaign?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// What the sheet edits: a copy of the campaign, or the new one.
    @State private var draft = Campaign(name: "", game: .pathfinder, isSociety: false)
    /// The last choice made when adding a campaign, so a Society GM gets the box checked and a home GM doesn't.
    @AppStorage("lastCampaignWasSociety") private var lastWasSociety = false

    var body: some View {
        NavigationStack {
            Form {
                PaintedSection {
                    CampaignFields(draft: $draft)
                    if !switchOffEffects.isEmpty { switchOffWarning }
                    if draft.isSociety {
                        CampaignEventIDField(eventID: $draft.eventID)
                        Text("Reporting a session to Paizo checks the Event ID. "
                             + "Your Org Play ID is on My Card in People.")
                            .font(.footnote).quiet()
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("\(campaign == nil ? "New" : "Edit") \(draft.kindTitle)")
            .onAppear {
                if let campaign { draft = campaign } else { draft.isSociety = lastWasSociety }
            }
            .toolbar {
                PaintedBarItem(.cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
                PaintedBarItem(.confirmationAction) {
                    Button(campaign == nil ? "Add" : "Save", action: save)
                        .paintedButton(.primary)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .paintedSheet(for: campaign?.game)
        }
        .sheetFrame(minWidth: 360, minHeight: 260)
    }

    /// What switching Society play off would hide, while the box is off on a campaign saved with it on.
    private var switchOffEffects: [String] {
        guard let campaign, campaign.isSociety, !draft.isSociety else { return [] }
        return model.library.effectsOfLeavingSociety(campaign.id)
    }

    private var switchOffWarning: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text("Turning off Society play:")
                ForEach(switchOffEffects, id: \.self) { Text("• \($0)") }
                Text("Nothing is deleted. Turning it back on shows it all again.")
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
        .font(.footnote)
    }

    private var trimmedName: String { draft.name.trimmingCharacters(in: .whitespaces) }

    /// The Event ID is kept when Society play is switched off, so switching it back on brings it back. The sheet
    /// no longer offers a Default GM Org Play ID (R13.4): one an older version stored is kept as it is.
    private func save() {
        draft.name = trimmedName
        draft.eventID = draft.eventID.trimmingCharacters(in: .whitespaces)
        if campaign == nil {
            lastWasSociety = draft.isSociety
            model.addCampaign(draft)
        } else {
            model.library.save(draft)
        }
        dismiss()
    }
}

/// A `.turnkeeper` file for the exporter.
struct LibraryDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.turnkeeperLibrary]
    var data: Data
    var fileName: String

    init(data: Data, fileName: String) {
        self.data = data
        self.fileName = fileName
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        fileName = configuration.file.filename ?? "Turnkeeper.turnkeeper"
    }

    func fileWrapper(configuration _: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// A campaign's icon: the Pathfinder or Starfinder Society emblem for Society play, else the game's symbol.
private struct CampaignIcon: View {
    let campaign: Campaign
    /// The emblem grows with the text, as the symbols do.
    @ScaledMetric(relativeTo: .body) private var emblemHeight: CGFloat = 18

    var body: some View {
        if campaign.isSociety, let emblem = SocietyEmblem(campaign.game).image {
            emblem
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: emblemHeight)
                // Decorative: the row's name says which campaign it is.
                .accessibilityHidden(true)
        } else {
            Image(systemName: campaign.game == .starfinder ? "sparkles" : "shield")
        }
    }
}

private extension SocietyEmblem {
    /// The emblem of the game's Society.
    init(_ game: Game) {
        self = game == .starfinder ? .starfinder : .pathfinder
    }
}
