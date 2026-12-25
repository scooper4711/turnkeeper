import BattleCards
import Bestiary
import CoreTransferable
import ImageIO
import PaintedSkins
import SwiftUI
import TurnkeeperKit
import UniformTypeIdentifiers

/// The player screen as a picture to post, for a table that plays by Discord (R4.16): the encounter and the round
/// above the order and the acting combatant's card back, in the board's style, at a fixed size whatever the device.
/// It is laid out at 800 by 450 points and drawn at twice that, 1600 by 900 pixels: Discord shows a picture about
/// 550 pixels wide until it is opened, and text laid out for 1600 points would be too small to read there.
enum PlayerScreenPicture {
    static let size = CGSize(width: 800, height: 450)
    static let scale: CGFloat = 2

    /// A PNG of the fight as the players see it now, or nil if it can't be drawn. The acting combatant's art is
    /// loaded first: a picture is drawn in one pass, with no time for a picture to arrive.
    @MainActor
    static func png(of controller: BoardController, model: AppModel) async -> Data? {
        let fight = controller.playerScreen
        let entry = model.entry(fight.activeKey)
        let path = entry?.art.picture ?? ""
        let art = path.isEmpty ? nil : await model.artPicture(for: path, maxPixels: 1200)
        // The order is drawn first at its own height, then fitted into the page whole: a long fight gets smaller
        // evenly, rather than being cut off or shrinking some names and not others.
        let orderWidth = entry == nil ? size.width - 2 * margin : (size.width - 3 * margin) / 2
        guard let order = render(PlayerScreenOrder(lines: fight.lines).frame(width: orderWidth),
                                 model: model, proposed: ProposedViewSize(width: orderWidth, height: nil))
        else { return nil }
        let page = PlayerScreenPage(caption: caption(of: controller), order: order, entry: entry,
                                    name: fight.activeName, art: art)
            .frame(width: size.width, height: size.height)
        return render(page, model: model, proposed: ProposedViewSize(size)).flatMap(encoded)
    }

    static let margin: CGFloat = 16

    @MainActor
    private static func render(_ view: some View, model: AppModel, proposed: ProposedViewSize) -> CGImage? {
        let renderer = ImageRenderer(content: view
            .battleCardEnvironment(model)
            .boardSkin(for: model.game)
            .environment(model)
            .environment(\.colorScheme, .dark))
        renderer.proposedSize = proposed
        renderer.scale = scale
        return renderer.cgImage
    }

    /// "A: Ambush on the Docks · 16–18 CP — Round 2": the encounter and, once combat has begun, the round.
    @MainActor
    static func caption(of controller: BoardController) -> String {
        let name = controller.session?.name ?? ""
        guard controller.state.phase == .active else { return name }
        let round = "Round \(controller.state.round)"
        return name.isEmpty ? round : "\(name) — \(round)"
    }

    private static func encoded(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

/// What the picture shows: the caption, then the order, fitted, beside the acting combatant's card back, on the
/// board's surface.
private struct PlayerScreenPage: View {
    let caption: String
    let order: CGImage
    let entry: BestiaryIndexEntry?
    let name: String
    let art: CGImage?

    var body: some View {
        ZStack {
            PadBackground()
            VStack(alignment: .leading, spacing: 8) {
                Text(caption)
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                HStack(alignment: .top, spacing: PlayerScreenPicture.margin) {
                    Image(decorative: order, scale: PlayerScreenPicture.scale)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    if let entry {
                        CardBack(name: name, game: entry.game, traits: entry.traits.traits) {
                            if let art {
                                Image(decorative: art, scale: 1).resizable().interpolation(.high).scaledToFit()
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .padding(PlayerScreenPicture.margin)
        }
    }
}

/// The picture for the share sheet, drawn when the GM picks where it goes.
struct PlayerScreenShareItem: Transferable {
    let controller: BoardController
    let model: AppModel

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            guard let data = await PlayerScreenPicture.png(of: item.controller, model: item.model) else {
                throw PlayerScreenPictureError.notDrawn
            }
            return data
        }
        .suggestedFileName("Player Screen.png")
    }
}

enum PlayerScreenPictureError: Error, LocalizedError {
    case notDrawn

    var errorDescription: String? { "Sharing the player screen failed: its picture couldn't be drawn." }
}

/// Copy Player Screen, and on iPad and iPhone Share Player Screen…, in a board's Fight menu (R4.16).
struct PlayerScreenPictureItems: View {
    let controller: BoardController
    @Environment(AppModel.self) private var model

    var body: some View {
        Button("Copy Player Screen", systemImage: "photo.on.rectangle", action: copy)
            .accessibilityIdentifier("copyPlayerScreen")
        #if os(iOS)
        ShareLink(item: PlayerScreenShareItem(controller: controller, model: model),
                  preview: SharePreview("Player Screen")) {
            Label("Share Player Screen…", systemImage: "square.and.arrow.up")
        }
        #endif
    }

    private func copy() {
        Task {
            guard let png = await PlayerScreenPicture.png(of: controller, model: model) else {
                model.errorMessage = PlayerScreenPictureError.notDrawn.errorDescription?
                    .replacingOccurrences(of: "Sharing", with: "Copying")
                return
            }
            model.pasteboard.copy(png: png)
            model.statusMessage = "The player screen is on the clipboard."
        }
    }
}
