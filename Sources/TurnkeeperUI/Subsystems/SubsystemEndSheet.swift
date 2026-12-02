import TurnkeeperKit
import SwiftUI

/// The run has come to an end: finish it, or keep going.
struct SubsystemEndSheet: View {
    let controller: SubsystemController

    var body: some View {
        if let ending = controller.endingToShow {
            VStack(spacing: 18) {
                Image(systemName: controller.run.isWon(ending) ? "trophy.fill" : "flag.checkered")
                    .font(.system(size: 54)).foregroundStyle(.yellow)
                Text(controller.run.title(of: ending)).font(.largeTitle.bold()).multilineTextAlignment(.center)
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

}
