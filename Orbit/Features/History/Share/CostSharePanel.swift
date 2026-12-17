import AppKit
import SwiftUI

/// The share popover: the image exactly as it will be sent, wide or portrait, then Copy and Share.
struct CostSharePanel: View {
    let content: CostShareContent
    @State private var look: CostShareLook = .wide
    /// Rendered PNGs by look, drawn once per popover; Copy sends these bytes as they are.
    @State private var images: [CostShareLook: Data] = [:]
    @State private var failed = false
    @State private var copied = false

    private static let previewWidth: CGFloat = 460
    private static let portraitHeight: CGFloat = 400

    /// Wide fills the width; portrait keeps a set height so the popover doesn't grow too tall.
    private var previewHeight: CGFloat {
        look == .wide ? Self.previewWidth * look.size.height / look.size.width : Self.portraitHeight
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Share costs").font(Theme.plain(13, .semibold))
                Spacer()
                CapsuleSwitch(options: CostShareLook.allCases, selection: $look) { $0.title }
                    .accessibilityLabel("Image shape")
            }
            preview
                .frame(width: Self.previewWidth, height: previewHeight)
                .animation(Motion.settle, value: look)
            HStack(spacing: 10) {
                Text(size).font(Theme.plain(11)).foregroundStyle(Theme.faint)
                Spacer()
                Button {
                    guard let png = images[look] else { return }
                    CostShareRenderer.copy(png)
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .disabled(images[look] == nil)
                ShareLink(item: CostShareFile(content: content, look: look), preview: SharePreview(content.shareTitle)) {
                    Label("Share…", systemImage: "square.and.arrow.up")
                }
                .disabled(images[look] == nil)
            }
        }
        .padding(18)
        .task(id: look) { render() }
        .onChange(of: look) { copied = false }
        // Costs can change while the popover is open (repos read, a price edited); draw again then.
        .onChange(of: content.total) {
            images = [:]
            copied = false
            render()
        }
        #if DEBUG
        .onAppear { if LaunchOptions.current.draft == "portrait" { look = .card } }
        #endif
    }

    @ViewBuilder
    private var preview: some View {
        if let png = images[look], let image = NSImage(data: png) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.hair))
                .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
        } else if failed {
            Text(CostShareError.render.localizedDescription)
                .font(Theme.plain(12)).foregroundStyle(Theme.alert)
        } else {
            ProgressView().controlSize(.small)
        }
    }

    /// "1200 × 675 PNG".
    private var size: String {
        "\(Int(look.size.width * 2)) × \(Int(look.size.height * 2)) PNG"
    }

    private func render() {
        guard images[look] == nil else { return }
        if let png = CostShareRenderer.png(content, look: look) {
            images[look] = png
            failed = false
        } else {
            failed = true
        }
    }
}
