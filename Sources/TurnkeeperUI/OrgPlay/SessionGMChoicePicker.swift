import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// Who reports the session, Me or Another GM (R14.8.1): a segmented picker, or on a painted page a row of chips under
/// the same identifier, each a button named by its title (R11.7).
struct SessionGMChoicePicker: View {
    let choice: Binding<SessionGMChoice>
    let canChooseMe: Bool
    let identifier: String
    @PageSkin private var skin

    private static let options = [PaintedOption(value: SessionGMChoice.me, title: "Me"),
                                  PaintedOption(value: SessionGMChoice.anotherGM, title: "Another GM")]

    var body: some View {
        if skin == nil {
            picker
                .disabled(!canChooseMe)
                .accessibilityIdentifier(identifier)
        } else {
            LabeledContent {
                picker.paintedChoice(choice, options: Self.options)
                    // A group the chips are found in, as the segmented control's segments are.
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(identifier)
                    .disabled(!canChooseMe)
            } label: {
                Text("Reported by").paintedLabel()
            }
        }
    }

    private var picker: some View {
        Picker("Reported by", selection: choice) {
            Text("Me").tag(SessionGMChoice.me)
            Text("Another GM").tag(SessionGMChoice.anotherGM)
        }
        .pickerStyle(.segmented)
    }
}
