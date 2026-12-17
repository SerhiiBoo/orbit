import AppKit
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// Shares the page's current breakdown as a PNG, wide or portrait. The image is drawn only when
/// a share target asks for it.
struct CostShareButton: View {
    let content: CostShareContent

    var body: some View {
        Menu {
            ForEach(CostShareLook.allCases, id: \.self) { look in
                ShareLink(item: CostShareFile(content: content, look: look), preview: SharePreview(content.shareTitle)) {
                    Text(look.menuTitle)
                }
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(Theme.plain(11, .semibold))
                .foregroundStyle(Theme.sub)
                .frame(width: 28, height: 26)
                .background(Capsule().fill(Theme.ink.opacity(0.05)))
                .overlay(Capsule().stroke(Theme.hair))
                .contentShape(Capsule())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .fixedSize()
        .buttonStyle(.pointer)
        .help("Share an image of these costs")
        .accessibilityLabel("Share costs")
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
}
