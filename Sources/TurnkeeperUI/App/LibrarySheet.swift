import AppNotices
import SwiftUI
import TablesideAccounts

/// A sheet about the whole library, opened from the campaign sidebar's toolbar or the File menu.
enum LibrarySheet: String, Identifiable {
    case newCampaign
    case creatureArt
    case shareWithPlayers
    case followTable
    case about
    case accounts

    var id: String { rawValue }

    @ViewBuilder @MainActor
    var content: some View {
        switch self {
        case .newCampaign: CampaignSheet(campaign: nil)
        case .creatureArt: CreatureArtView()
        case .shareWithPlayers: TableShareSheet()
        case .followTable: FollowTableSheet()
        case .about: AboutSheet(info: .turnkeeper)
        case .accounts: PaizoAccountsSheet()
        }
    }
}

/// Accounts on the iPad and iPhone, from the planner's ⋯ menu: the Paizo Organized Play account. It never opens
/// by itself; Report to Paizo asks for a sign-in only when paizo.com does.
struct PaizoAccountsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        AccountsSheet { AccountSection(provider: model.paizoAccount) }
            .onAppear { model.paizoAccount.refresh() }
            .sheetFrame(minWidth: 420, minHeight: 320)
    }
}

#if os(macOS)
/// Accounts on the Mac, as a tab of Settings (⌘,).
struct TurnkeeperSettings: View {
    /// Read in the body, so an open Settings window follows when the demo opens or closes.
    let shown: ShownLibrary

    var body: some View {
        TabView {
            AccountsSettingsTab { AccountSection(provider: shown.model.paizoAccount) }
        }
        .frame(width: 460)
        .frame(minHeight: 240)
        .onAppear { shown.model.paizoAccount.refresh() }
    }
}
#endif

/// The campaign sidebar's buttons as File menu commands, so they're there however narrow or hidden the sidebar is.
/// On the iPad they show in the menu bar a keyboard brings up.
struct LibraryCommands: Commands {
    let shown: ShownLibrary
    private var model: AppModel { shown.model }

    var body: some Commands {
        // Every window shows the same library, so a new campaign takes the place of New Window, and its ⌘N.
        // The iPad app must replace it too: run on a Mac, keeping New Window ⌘N beside it crashes at launch.
        CommandGroup(replacing: .newItem) { newCampaign }
        CommandGroup(after: .importExport) {
            Button("Import Library…") { model.isImportingLibrary = true }
            Button("Export…") {
                if let id = model.selectedCampaignID { model.beginExport(of: model.selection, in: id) }
            }
            .disabled(model.selectedCampaignID == nil)
            Divider()
            Button(model.cloudSyncStatusText) {}.disabled(true)
            Button("Creature Art…") { model.librarySheet = .creatureArt }
            Divider()
            Button("Share with Players…") { model.librarySheet = .shareWithPlayers }
            Button("Follow a Table…") { model.librarySheet = .followTable }
            TryDemoButton().environment(shown)
        }
    }

    private var newCampaign: some View {
        Button("New Campaign…") { model.librarySheet = .newCampaign }
            .keyboardShortcut("n")
    }
}
