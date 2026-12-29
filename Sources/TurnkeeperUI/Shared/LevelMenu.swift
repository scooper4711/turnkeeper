import PaintedSkins
import SwiftUI

/// A character's level as a pop-up menu, 1 to 20: one tap and a pick, where a stepper takes a tap for every
/// level. It reads "Level 7" and takes only the room that needs, so it lines up with the text around it and
/// sits in a row beside other controls. VoiceOver and UI tests find it as "Level" with the number as its value;
/// the menu's choices are "Level 1" to "Level 20".
struct LevelMenu: View {
    @Binding var level: Int

    var body: some View {
        Menu {
            LevelChoices(level: $level)
        } label: {
            LevelMenuLabel(level: level)
        }
        .paintedMenu()
        .fixedSize()
        .accessibilityLabel("Level")
        .accessibilityValue("\(level)")
    }
}

/// A level menu that is a row of a list by itself: the menu is as wide as the row, so a tap anywhere on the row
/// opens it. `LevelMenu` alone in a row opens only where its text is, though the row looks like one control.
struct LevelMenuRow: View {
    @Binding var level: Int

    var body: some View {
        Menu {
            LevelChoices(level: $level)
        } label: {
            LevelMenuLabel(level: level)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .paintedMenu()
        .accessibilityLabel("Level")
        .accessibilityValue("\(level)")
    }
}

/// The levels to pick from: 1 to 20, widened to hold a level outside it (a member who follows a party at level 0
/// or 21), so the menu always shows the level in effect.
private struct LevelChoices: View {
    @Binding var level: Int

    var body: some View {
        Picker("Level", selection: $level) {
            ForEach(Array(min(level, 1)...max(level, 20)), id: \.self) { Text("Level \($0)").tag($0) }
        }
        // On the Mac a menu otherwise puts the levels in a submenu of their own (#443).
        .pickerStyle(.inline)
        .labelsHidden()
    }
}

/// "Level 7" with the chevron that marks it as a menu. On a painted page the level is in the skin's number box
/// (R11.7); VoiceOver reads the menu's own label and value either way.
private struct LevelMenuLabel: View {
    let level: Int
    @PageSkin private var skin

    var body: some View {
        HStack(spacing: 4) {
            if skin?.face(.numberBox) == nil {
                Text("Level \(level)")
            } else {
                PaintedLevelBox(level: level)
            }
            MenuChevron()
        }
    }
}

/// The chevron that marks a text label as a pop-up menu, on iPhone and iPad: up and down as the system's, and a
/// single one on a painted page, where `paintedMenu()` draws the Mac's too.
struct MenuChevron: View {
    #if !os(macOS)
    @PageSkin private var skin
    #endif

    var body: some View {
        // The Mac draws its own indicator on a menu button, so the chevron would show twice there.
        #if !os(macOS)
        Image(systemName: skin == nil ? "chevron.up.chevron.down" : "chevron.down").imageScale(.small)
        #endif
    }
}
