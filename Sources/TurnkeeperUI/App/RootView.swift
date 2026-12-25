import BattleCards
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The planner, or a board while a fight or a subsystem is open.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var following = TableFollowing.shared
    @AppStorage(AppSkins.style) private var style
    @State private var isAskingForUpdate = false

    var body: some View {
        @Bindable var model = model
        Group {
            if let key = Self.demoCardBackKey {
                // `--demo back <key>`: one creature's player view, for checking card backs.
                if let entry = model.entry(key) { CardBackView(entry: entry) }
            } else if let session = model.activeSession {
                if session.subsystem == nil {
                    BoardView(sessionID: session.id)
                } else {
                    SubsystemBoardView(sessionID: session.id)
                }
            } else {
                PlannerView()
            }
        }
        .battleCardEnvironment(model)
        .boardSkin(for: model.game)
        .battleCardFullScreenHost()
        .alert("Turnkeeper", isPresented: errorBinding) {
            if let url = model.errorSheetURL {
                Button("Open on Demiplane") {
                    openURL(url)
                    clearError()
                }
            }
            Button("OK") { clearError() }
        } message: {
            Text(model.errorMessage ?? "")
        }
        .onChange(of: model.needsUpdateToSync, initial: true) { isAskingForUpdate = model.needsUpdateToSync }
        .alert("Update Turnkeeper", isPresented: $isAskingForUpdate) {
            Button("OK") {}
        } message: {
            Text("""
                Another of your devices has a newer version of Turnkeeper. Its changes won't show here, and some \
                changes made here won't reach it, until Turnkeeper is updated on this device.
                """)
        }
        .overlay(alignment: .bottom) { StatusToast() }
        // Over everything, and nothing under it is closed: a GM's device can follow another table and come back.
        // Outside battleCardEnvironment, so it gets the card UI art here; the creatures' art comes from the table.
        .overlay {
            if following.isViewerOpen {
                TableViewer()
                    .environment(\.cardArt, BoardStyle.cardArt(style, bestiary: model.bestiary))
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut, value: following.isViewerOpen)
        // Here rather than in the sidebar, which isn't there while it is hidden or a fight is on screen.
        .sheet(item: $model.librarySheet) { $0.content }
        .fileImporter(isPresented: $model.isImportingLibrary,
                      allowedContentTypes: [.turnkeeperLibrary, .json]) { result in
            if case let .success(url) = result { model.importLibraryFile(url) }
        }
        .sheet(item: $model.exportSelection) { ExportSheet(selection: $0) }
        .sheet(item: reportTarget(fullScreen: false)) { ReportSessionSheet(target: $0) }
        #if os(iOS)
        // With a kept form beside its fields the report takes the screen: an iPad's sheet is too narrow for both.
        .fullScreenCover(item: reportTarget(fullScreen: true)) { ReportSessionSheet(target: $0) }
        #endif
        // Offered, not forced: the GM may have another fight to run, or be done later from the session's page.
        .alert("That was the scenario's last encounter", isPresented: donePlayingOfferBinding,
               presenting: model.donePlayingOffer) { _ in
            Button("Done Playing") { model.acceptDonePlayingOffer() }
                .accessibilityIdentifier("donePlayingOffer")
            Button("Not Now", role: .cancel) {}
        } message: { session in
            Text("Done playing \(session.label())? You can also do it later from the session's page.")
        }
        // Here, since a board, a session's page and the campaign's list all ask it.
        .alert("Delete this fight?", isPresented: deletingFightBinding, presenting: model.fightToDelete) { fight in
            Button("Delete Fight", role: .destructive) { model.deleteFight(fight.id) }
            Button.cancel()
        } message: { fight in
            Text(fight.isInProgress ? "“\(fight.name)” is still running. You can't undo this."
                 : "“\(fight.name)” will be gone. You can't undo this.")
        }
        // Outermost, so the window and all it presents wear it (#229).
        .skinAppearance(for: model.game)
    }

    private static var demoCardBackKey: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--demo"), arguments.indices.contains(index + 2),
              arguments[index + 1] == "back" else { return nil }
        return arguments[index + 2]
    }

    /// The report to present as a sheet, or over the whole screen: one of the two at a time.
    private func reportTarget(fullScreen: Bool) -> Binding<ReportTarget?> {
        Binding {
            model.reportTarget.flatMap { $0.opensFullScreen == fullScreen ? $0 : nil }
        } set: { target in
            if target == nil, model.reportTarget?.opensFullScreen == fullScreen { model.reportTarget = nil }
        }
    }

    private var donePlayingOfferBinding: Binding<Bool> {
        Binding(get: { model.donePlayingOffer != nil }, set: { if !$0 { model.donePlayingOffer = nil } })
    }

    private var deletingFightBinding: Binding<Bool> {
        Binding(get: { model.fightToDelete != nil }, set: { if !$0 { model.fightToDelete = nil } })
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { clearError() } })
    }

    private func clearError() {
        model.errorMessage = nil
        model.errorSheetURL = nil
    }
}

/// A passing message at the bottom of the window that fades after a few seconds.
private struct StatusToast: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let message = model.statusMessage {
            Text(message)
                .font(.callout)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .padding(.bottom, 24)
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(5))
                    model.statusMessage = nil
                }
                .onTapGesture { model.statusMessage = nil }
        }
    }
}
