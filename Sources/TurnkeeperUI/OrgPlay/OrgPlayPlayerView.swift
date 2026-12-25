import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A person's page in People (R14.13.6): their name, Org Play ID and notes, their own characters by game, the
/// sessions they played or were the GM of, and Merge with… and Delete Person….
///
/// What the GM types goes into the model's draft (`AppModel.personDraft`) and is saved when the field or the page is
/// left, never with every key: a value half typed or emptied in passing would sync, and could beat another device's
/// (R14.12.4). Only what was edited is written, onto the person as stored then, so a change from another device to a
/// field left alone stays.
///
/// The page is painted in the skin of the campaign selected before People (R11.7), and is the pattern for the other
/// painted pages: see the guide in `Skins/PaintedDetail.swift`.
struct OrgPlayPlayerView: View {
    let player: OrgPlayPlayer
    @Environment(AppModel.self) private var model
    @FocusState private var focus: PersonField?
    @State private var removing: CharacterDraft?
    @State private var deleting: OrgPlayPlayer?
    @State private var isMerging = false

    var body: some View {
        Form {
            PersonDetailsSection(draft: draft, focus: $focus, isGM: player.isGM)
            PersonCharactersSection(draft: draft, focus: $focus, removing: $removing, save: saveEdited)
            PersonSessionsSection(player: player)
            housekeepingSection
        }
        .formStyle(.grouped)
        // Before the dialogs and the sheet below, which stay the system's.
        .paintedPage()
        .navigationTitle(player.isGM ? "My Card" : player.distinctName)
        .onSubmit { model.savePersonDraft() }
        .onChange(of: focus) { saveEdited() }
        // A person selected before they were in the library, as one still to come from another device.
        .onAppear { if model.personDraft == nil { model.startPersonDraft() } }
        // As stored anew, after a save or a change from another device: all but the field the GM is typing in.
        .onChange(of: player) { _, now in model.personDraft?.rebase(on: now, keeping: focus) }
        // Leaving the page saves in the model. This is for a page that goes away while it stays selected, as when a
        // fight opens over the planner.
        .onDisappear { model.savePersonDraft() }
        // On the form, not on a section: a sheet or a dialog there closes itself on the iPad when the section is
        // made again.
        .asksBeforeRemovingCharacter($removing) { model.library.removeCharacter($0.id, from: player.id) }
        .asksBeforeDeletingPerson($deleting) { model.leavePage(ofDeleted: $0) }
        .sheet(isPresented: $isMerging) { mergeForm }
    }

    /// Merge with… for everyone, and Delete Person… for everyone but Me as GM, who can't be deleted (R14.13.3).
    private var housekeepingSection: some View {
        PaintedSection {
            HStack {
                Button("Merge with…", systemImage: "arrow.triangle.merge") {
                    model.savePersonDraft()
                    isMerging = true
                }
                // My Card before anything is filled in is no one yet, so nothing can merge into it.
                .disabled(model.library.activeOrgPlayPlayers.count < 2 || !isStored)
                .accessibilityIdentifier("mergePerson")
                .paintedButton()
                Spacer()
                if !player.isGM {
                    Button("Delete Person…", systemImage: "trash", role: .destructive) { deleting = player }
                        .accessibilityIdentifier("deletePerson")
                        .paintedButton(.destructive)
                }
            }
            // Two buttons in one row of a form: without this a tap anywhere on the row presses both.
            .buttonStyle(.borderless)
        }
    }

    private var isStored: Bool {
        model.library.orgPlayPlayers.contains { $0.id == player.id && !$0.isDeleted }
    }

    private var mergeForm: some View {
        MergePeopleForm(first: player.id) { merge, removed in
            isMerging = false
            model.showKept(merge, insteadOf: removed)
        }
        .peopleSheet()
    }

    /// Saves what was edited, but for the field the keyboard is in, which may be half typed.
    private func saveEdited() {
        model.savePersonDraft(except: focus)
    }

    /// The model's draft, while it is this person's: the page may still show for a moment after another is selected.
    private var draft: Binding<PersonDraft> {
        Binding {
            model.personDraft.flatMap { $0.playerID == player.id ? $0 : nil } ?? PersonDraft(player)
        } set: { edited in
            if model.personDraft?.playerID == edited.playerID { model.personDraft = edited }
        }
    }
}

/// A person's name, Org Play ID and notes, first on their page. A view of its own, inside the painted form: the
/// page's own view is outside it, and would read no skin for the prompts.
private struct PersonDetailsSection: View {
    @Binding var draft: PersonDraft
    var focus: FocusState<PersonField?>.Binding
    let isGM: Bool
    @PageSkin private var skin

    var body: some View {
        PaintedSection {
            TextField("Name", text: $draft.details.name, prompt: Text("Name").paintedPrompt(on: skin))
                .focused(focus, equals: .name)
                .accessibilityIdentifier("personName")
                .nameEntry()
                .fieldLabel("Name")
            LabeledContent {
                DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength,
                            value: $draft.details.societyID)
                    .focused(focus, equals: .societyID)
                    .accessibilityIdentifier("personSocietyID")
                    .paintedField()
            } label: {
                Text("Org Play ID").paintedLabel()
            }
            // Flat has no prompt of its own here: iOS shows the title in its gray, which a well makes too faint.
            TextField("Notes", text: $draft.details.notes,
                      prompt: skin.map { Text("Notes").paintedPrompt(on: $0) }, axis: .vertical)
                .lineLimit(2...6)
                .focused(focus, equals: .notes)
                .accessibilityIdentifier("personNotes")
                .fieldLabel("Notes", stacked: true)
        } footer: {
            if isGM { Text("This is you. Your sessions report under your Org Play ID.") }
        }
    }
}
