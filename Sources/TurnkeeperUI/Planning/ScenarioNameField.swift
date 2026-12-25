import OrganizedPlay
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// A scenario's Name field, with the published adventures whose code or title matches it, from Warhorn's catalog, as
/// rows under it (R12). Only typing searches: the name the field opened with isn't sent. Typing cancels a search that
/// is out of date. Outside Society play it is the plain field. The search runs from the field itself: in a Form, an
/// empty row never appears, so a task on the matches alone would never start.
struct ScenarioNameField: View {
    @Binding var text: String
    var prompt: String?
    let campaign: Campaign?
    /// The title of the adventure picked before the field opened, in New Scenario: a field that shows it doesn't search
    /// again.
    var pickedTitle = ""
    let pick: (PublishedAdventure) -> Void
    @Environment(AppModel.self) private var model
    @State private var answer = Answer()
    /// The text the field opened with.
    @State private var openingText: String?
    /// The title of the match last picked here, for an adventure that brings no code or cover to mark it picked.
    @State private var pickedHere = ""
    @PageSkin private var skin

    /// Warhorn's answer, with the text it answers.
    private struct Answer {
        var text = ""
        var results = AdventureSearchResults.none
        var failure = ""
    }

    var body: some View {
        Group {
            TextField("Name", text: $text, prompt: promptText).titleEntry()
                .paintedField()
                .task(id: text) { await lookUp() }
            ForEach(shown, id: \.self) { adventure in
                Button {
                    pickedHere = adventure.title
                    pick(adventure)
                } label: {
                    SuggestionRow(adventure: adventure)
                }
                    // A plate, so a match reads as a choice (#279); in the page's ink, as tinted or gray it's too pale.
                    .skinButton(.plain) { $0.buttonStyle(.bordered).tint(.primary) }
                    .accessibilityIdentifier("scenarioSuggestion")
            }
            if let note {
                Text(note).font(.footnote).quiet()
            }
        }
    }

    /// The prompt, in the well's ink when painted; Flat without one, the system's own ("Name").
    private var promptText: Text? {
        if let prompt { return Text(prompt).paintedPrompt(on: skin) }
        return skin.map { Text("Name").paintedPrompt(on: $0) }
    }

    private var isPicked: Bool { [pickedTitle, pickedHere].contains { !$0.isEmpty && $0 == text } }

    private var shown: [PublishedAdventure] {
        isPicked ? [] : Array(answer.results.adventures.prefix(ScenarioSearch.shownMatches))
    }

    private var note: String? {
        if isPicked || answer.text != text { return nil }
        if !answer.failure.isEmpty { return answer.failure }
        let isCut = !answer.results.isComplete || answer.results.adventures.count > ScenarioSearch.shownMatches
        return isCut ? ScenarioSearch.moreText : nil
    }

    /// Waits for a pause in the typing, then asks Warhorn. A newer text cancels this search.
    private func lookUp() async {
        let asked = text
        if openingText == nil { openingText = asked }
        guard let society = campaign?.societyCampaign, !isPicked, asked != openingText else {
            answer = Answer(text: asked)
            return
        }
        do {
            try await Task.sleep(for: ScenarioSearch.pause)
            let results = try await model.adventureSearch.adventures(matching: asked, in: [society])
            try Task.checkCancellation()
            answer = Answer(text: asked, results: results)
        } catch {
            if Task.isCancelled { return }
            answer = Answer(text: asked, failure: ScenarioSearch.failureText(for: error))
        }
    }
}

/// One match: its cover, title and levels.
private struct SuggestionRow: View {
    let adventure: PublishedAdventure

    var body: some View {
        HStack(spacing: 10) {
            CoverImage(url: adventure.coverArt, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(adventure.title)
                Text(details).font(.caption)
            }
            Spacer(minLength: 0)
        }
        // A painted plate has no room of its own at its ends.
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
    }

    private var details: String {
        let levels = adventure.levelRange.map { "Levels \(Scenario.levelText($0))" }
        return [adventure.campaign.shortName, levels].compactMap(\.self).joined(separator: " · ")
    }
}
