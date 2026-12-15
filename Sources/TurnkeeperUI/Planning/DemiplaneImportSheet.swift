import CharacterImport
import TurnkeeperKit
import CoreGraphics
import ImageIO
import PaintedSkins
import SwiftUI
import UniformTypeIdentifiers

/// Adds a shared character from Demiplane, or links a quick PC to one: by the sheet's link or ID, a pasted
/// image of the sheet's QR code, or (on iPad) scanning the code. Painted in the campaign's skin (R11.7).
struct DemiplaneImportSheet: View {
    let partyID: UUID
    /// The quick PC being linked; nil to add new members.
    var memberID: UUID?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var isScanning = false
    /// Why the last import failed, shown here: an alert on the window would wait until this sheet closes.
    @State private var importError: String?
    /// The character's sheet page, when opening it there fixes the failure.
    @State private var importErrorURL: URL?

    private var reference: DemiplaneReference? { DemiplaneReference.parse(text) }

    var body: some View {
        NavigationStack {
            Form {
                PaintedSection {
                    PageSkinReader { skin in
                        TextField("Character link or ID", text: $text,
                                  prompt: skin.map { Text("Character link or ID").paintedPrompt(on: $0) },
                                  axis: .vertical)
                            .lineLimit(1...3)
                            .autocorrectionDisabled()
                            .paintedField()
                    }
                    HStack {
                        // One button for a link and a picture alike: two read "Paste" the same (#195).
                        PasteButton(supportedContentTypes: DemiplanePasteboard.types) { providers in paste(providers) }
                            .help("Paste the character's link, or a picture of its QR code")
                        #if os(iOS)
                        if QRScannerView.isAvailable {
                            // Borderless: in a Form row, buttons of another style all fire on a tap anywhere in it.
                            Button("Scan QR Code", systemImage: "qrcode.viewfinder") { isScanning = true }
                                .paintedButton()
                                .buttonStyle(.borderless)
                        }
                        #endif
                    }
                } footer: {
                    Text(footer)
                }
                if let progress = model.demiplaneProgress {
                    PaintedSection { ProgressView(progress) }
                }
                if let importError {
                    PaintedSection {
                        Label(importError, systemImage: "exclamationmark.triangle.fill")
                            .paintedWarning()
                            .foregroundStyle(.red)
                        if let importErrorURL {
                            Link("Open on Demiplane", destination: importErrorURL)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(memberID == nil ? "Add from Demiplane" : "Link to Demiplane")
            .onChange(of: text) {
                importError = nil
                importErrorURL = nil
            }
            .toolbar { toolbar }
            // Before the scanner, which keeps the system's look.
            .paintedSheet()
            .onDrop(of: [.image], isTargeted: nil) { providers in
                readQRCode(providers)
                return true
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $isScanning) {
                QRScannerView { payload in text = payload }
            }
            #endif
        }
        .sheetFrame(minWidth: 460, minHeight: 300)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.paintedButton() }
        ToolbarItem(placement: .confirmationAction) {
            Button("Import") { Task { await importReference() } }
                .paintedButton(.primary)
                .disabled(reference == nil || model.demiplaneProgress != nil)
        }
    }

    private var footer: String {
        reference == nil
            ? "Paste the link from the character sheet's address bar, or a picture of its QR code. Paste is "
                + "grayed out until you copy one. The player must share the character by link on Demiplane."
            : "A character. Importing has Demiplane export its sheet and reads it."
    }

    private func importReference() async {
        guard let reference else { return }
        importError = nil
        if await model.importFromDemiplane(reference, partyID: partyID, memberID: memberID) {
            dismiss()
        } else {
            showFailure()
        }
    }

    /// Moves the model's error into this sheet, so it shows now and not again once the sheet closes.
    private func showFailure() {
        importError = model.errorMessage
        importErrorURL = model.errorSheetURL
        model.errorMessage = nil
        model.errorSheetURL = nil
    }

    /// A pasted Demiplane link goes in the field; else a picture is read for its QR code, and other text goes in the
    /// field. A picture copied from a web page also carries its own address, which isn't the character's.
    private func paste(_ providers: [NSItemProvider]) {
        Task {
            let pasted = await DemiplanePasteboard.text(from: providers)
            if let pasted, DemiplaneReference.parse(pasted) != nil {
                text = pasted
            } else if DemiplanePasteboard.hasImage(providers) {
                readQRCode(providers)
            } else if let pasted {
                text = pasted
            } else {
                importError = ArtworkPasteboard.unusableMessage(for: providers)
            }
        }
    }

    private func readQRCode(_ providers: [NSItemProvider]) {
        Task {
            guard let data = await ArtworkPasteboard.imageData(from: providers),
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                importError = ArtworkPasteboard.unusableMessage(for: providers)
                return
            }
            let payloads = (try? QRCodeReader.payloads(in: image)) ?? []
            if let payload = payloads.first(where: { DemiplaneReference.parse($0) != nil }) {
                text = payload
            } else {
                importError = "Reading the QR code failed: the image has no Demiplane QR code."
            }
        }
    }
}

/// What the Demiplane sheet's Paste takes: a link (Safari's Copy puts only a URL on the pasteboard), text, or a
/// picture of a QR code.
enum DemiplanePasteboard {
    static let types: [UTType] = [.url, .plainText, .image]

    /// Whether one of the items is a picture.
    static func hasImage(_ providers: [NSItemProvider]) -> Bool {
        providers.contains { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }
    }

    /// The first link or text in the items, or nil when they hold only pictures.
    @MainActor
    static func text(from providers: [NSItemProvider]) async -> String? {
        for provider in providers {
            if let link = await link(from: provider) { return link }
            if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
               let data = await StatBlockPasteboard.data(from: provider, type: UTType.plainText.identifier),
               let text = String(data: data, encoding: .utf8) {
                return text
            }
        }
        return nil
    }

    @MainActor
    private static func link(from provider: NSItemProvider) async -> String? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
              let data = await StatBlockPasteboard.data(from: provider, type: UTType.url.identifier) else { return nil }
        return URL(dataRepresentation: data, relativeTo: nil)?.absoluteString ?? String(data: data, encoding: .utf8)
    }
}
