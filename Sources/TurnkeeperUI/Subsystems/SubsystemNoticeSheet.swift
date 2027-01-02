import FightRules
import TurnkeeperKit
import SwiftUI

/// A threshold, event or hint, one card at a time. Each must be dismissed before the run can move on.
struct SubsystemNoticeSheet: View {
    let controller: SubsystemController

    var body: some View {
        if let notice = controller.notices.first {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: symbol(for: notice.kind)).font(.title).foregroundStyle(.orange)
                    Text(notice.title).font(.title.bold())
                    Spacer()
                    if controller.notices.count > 1 {
                        Text("\(controller.notices.count - 1) to go").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if !notice.text.isEmpty { Text(notice.text).font(.title3) }
                Button {
                    controller.dismissNotice()
                } label: {
                    Text("Got It").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(28)
            .sheetFrame(minWidth: 460)
            .sensoryFeedback(.warning, trigger: notice.id)
            .id(notice.id)
        }
    }

    private func symbol(for kind: SubsystemNotice.Kind) -> String {
        switch kind {
        case .threshold: "flag.fill"
        case .event: "bell.badge.fill"
        case .overcome: "checkmark.seal.fill"
        case .hint: "lightbulb.fill"
        case .ended: "flag.checkered"
        }
    }
}
