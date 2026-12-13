import SwiftUI

/// A character's level as a pop-up menu, 1 to 20: one tap and a pick, where a stepper takes a tap for every
/// level. It reads "Level 7" and takes only the room that needs, so it lines up with the text around it and
/// sits in a row beside other controls. VoiceOver and UI tests find it as "Level" with the number as its value;
/// the menu's choices are "Level 1" to "Level 20".
struct LevelMenu: View {
    @Binding var level: Int

    var body: some View {
        Menu {
            Picker("Level", selection: $level) {
                ForEach(levels, id: \.self) { Text("Level \($0)").tag($0) }
            }
        } label: {
            HStack(spacing: 4) {
                Text("Level \(level)")
                MenuChevron()
            }
        }
        .fixedSize()
        .accessibilityLabel("Level")
        .accessibilityValue("\(level)")
    }

    /// 1 to 20, widened to hold a level outside it (a member who follows a party at level 0 or 21), so the
    /// menu always shows the level in effect.
    private var levels: [Int] { Array(min(level, 1)...max(level, 20)) }
}

/// The up-and-down chevron that marks a text label as a pop-up menu, on iPhone and iPad.
struct MenuChevron: View {
    var body: some View {
        // The Mac draws its own indicator on a menu button, so the chevron would show twice there.
        #if !os(macOS)
        Image(systemName: "chevron.up.chevron.down").imageScale(.small)
        #endif
    }
}
