import Foundation

/// What a demo shows: the one a GM opens with Try the Demo has everything, and the launch arguments pick for the UI
/// tests and screenshots (`DemoLibrary` lists them).
public struct DemoOptions: Sendable, Equatable {
    /// Whether the GM opened the demo in the app, so it says what it is wherever something would be sent or typed.
    public var isTour = false
    /// Drawn stand-in art for the planned creatures (`--demo-art`).
    public var hasArt = false
    /// A drawn cover for the scenario (`--demo-cover`).
    public var hasCover = false
    /// Demo Form in Scan Form, and its first player in People (`--demo-form`).
    public var hasForm = false
    /// Campaigns of both games around the demo's own (`--demo-campaigns`).
    public var hasOtherCampaigns = false
    /// An Event ID and Org Play numbers, so a session can be reported (`--demo-report`).
    public var isReportable = false
    /// A home game in place of the Society event (`--demo-home`).
    public var isHome = false
    /// Persistent damage without dice (`--demo-fixed-damage`).
    public var isDamageFixed = false

    public init() {}

    /// As the launch arguments ask.
    public init(arguments: [String]) {
        hasArt = arguments.contains("--demo-art")
        hasCover = arguments.contains("--demo-cover")
        hasForm = arguments.contains("--demo-form")
        hasOtherCampaigns = arguments.contains("--demo-campaigns")
        isReportable = arguments.contains("--demo-report")
        isHome = arguments.contains("--demo-home")
        isDamageFixed = arguments.contains("--demo-fixed-damage")
    }

    /// The demo a GM opens with Try the Demo.
    public static let tour: DemoOptions = {
        var options = DemoOptions()
        options.isTour = true
        options.hasArt = true
        options.hasCover = true
        options.hasForm = true
        options.isReportable = true
        return options
    }()

    /// What the bar over the demo says. Only what holds: sharing with players does use the local network.
    public static let barText = "Demo: made-up campaigns. Nothing here is kept, and nothing goes to Paizo."
    /// What the demo says when its report is through.
    public static let reportedText = "Reported in the demo only. Nothing was sent to Paizo."
}
