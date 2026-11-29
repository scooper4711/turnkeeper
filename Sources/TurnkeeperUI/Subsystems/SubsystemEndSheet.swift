import TurnkeeperKit
import SwiftUI

/// The run has come to an end: finish it, or keep going.
struct SubsystemEndSheet: View {
    let controller: SubsystemController

    var body: some View {
        if let ending = controller.endingToShow {
            VStack(spacing: 18) {
                Image(systemName: symbol(for: ending)).font(.system(size: 54)).foregroundStyle(.yellow)
                Text(ending.title).font(.largeTitle.bold()).multilineTextAlignment(.center)
                Button {
                    controller.end()
                } label: {
                    Text("End").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                Button("Keep Going") { controller.keepGoing() }
            }
            .padding(32)
            .sheetFrame(minWidth: 380)
        }
    }

    private func symbol(for ending: Ending) -> String {
        switch ending {
        case .reachedEndPoint, .escaped, .infiltrated: "trophy.fill"
        case .outOfPoints, .oppositionWon, .outOfRounds, .caught, .discovered: "flag.checkered"
        }
    }
}
