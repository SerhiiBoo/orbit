import AppKit
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// Opens the share popover for the page's current breakdown.
struct CostShareButton: View {
    @Environment(AppModel.self) private var model
    let content: CostShareContent

    var body: some View {
        Button {
            model.panel = model.panel == .shareCosts ? nil : .shareCosts
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(Theme.plain(11, .semibold))
                .foregroundStyle(model.panel == .shareCosts ? Theme.text : Theme.sub)
                .frame(width: 28, height: 26)
                .background(Capsule().fill(Theme.ink.opacity(model.panel == .shareCosts ? 0.13 : 0.05)))
                .overlay(Capsule().stroke(Theme.hair))
                .contentShape(Capsule())
        }
        .buttonStyle(.pointer)
        .help("Share an image of these costs")
        .accessibilityLabel("Share costs")
        .panelPopover(.shareCosts) { CostSharePanel(content: content) }
    }
}

/// A share image as a file, named after what it shows.
struct CostShareFile: Transferable {
    let content: CostShareContent
    let look: CostShareLook

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .png) { file in
            let data = await MainActor.run { CostShareRenderer.png(file.content, look: file.look) }
            guard let data else { throw CostShareError.render }
            let name = "\(file.content.shareTitle) · \(file.look.fileSuffix).png"
            let url = URL.temporaryDirectory.appending(path: name)
            try data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

enum CostShareError: LocalizedError {
    case render

    var errorDescription: String? { "Orbit couldn't draw the cost image." }
}

@MainActor
enum CostShareRenderer {
    static func png(_ content: CostShareContent, look: CostShareLook) -> Data? {
        png(CostShareImage(content: content, look: look))
    }

    /// Draws at 2× in the dark appearance: Theme's colours follow the drawing appearance, not the view's scheme.
    static func png(_ view: some View) -> Data? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        var data: Data?
        let draw = {
            data = renderer.cgImage.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
        }
        if let dark = NSAppearance(named: .darkAqua) {
            dark.performAsCurrentDrawingAppearance(draw)
        } else {
            draw()
        }
        return data
    }

    /// Puts the image on the clipboard as one item with PNG and TIFF data, so every app can paste it once.
    static func copy(_ png: Data, to board: NSPasteboard = .general) {
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        if let tiff = NSImage(data: png)?.tiffRepresentation {
            item.setData(tiff, forType: .tiff)
        }
        board.clearContents()
        board.writeObjects([item])
    }
}
