#if os(macOS)
import SwiftUI

/// Puts the demo's bar in the Mac window's title bar, below the toolbar. In the window's content it would push the
/// toolbar's shadow down onto the first rows of every list.
struct DemoBarInTitle: NSViewRepresentable {
    /// Room for two lines, which a narrow window needs.
    static let height: CGFloat = 36
    let shown: ShownLibrary
    let isOn: Bool

    func makeNSView(context: Context) -> Anchor { Anchor(shown: shown) }

    func updateNSView(_ anchor: Anchor, context: Context) { anchor.isBarShown = isOn }

    /// Finds the window. A window can open while the demo is on, so it looks again when it gets one.
    final class Anchor: NSView {
        let bar = NSTitlebarAccessoryViewController()
        var isBarShown = false { didSet { place() } }

        init(shown: ShownLibrary) {
            super.init(frame: .zero)
            bar.layoutAttribute = .bottom
            // Full screen hides the title bar, and would hide this with it.
            bar.fullScreenMinHeight = DemoBarInTitle.height
            bar.view = NSHostingView(rootView: DemoBar(margin: 2).environment(shown)
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(DemoBar.color))
            bar.view.frame.size.height = DemoBarInTitle.height
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            place()
        }

        private func place() {
            guard let window else { return }
            let index = window.titlebarAccessoryViewControllers.firstIndex(of: bar)
            if isBarShown, index == nil { window.addTitlebarAccessoryViewController(bar) }
            if !isBarShown, let index { window.removeTitlebarAccessoryViewController(at: index) }
        }
    }
}
#endif
