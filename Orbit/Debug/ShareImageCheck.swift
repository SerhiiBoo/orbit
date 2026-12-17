#if DEBUG
import OrbitCore
import SwiftUI

/// `-shareImage -route history/<id>[/total] -snapshot <png>`: writes the share image through the same
/// renderer the Share button uses, then quits. `-shareLook wide|card` picks the look (wide by default);
/// `all` lays every look side by side, labelled.
enum ShareImageCheck {
    @MainActor
    static func run(_ model: AppModel, to path: String) -> Never {
        let parts = LaunchOptions.current.route?.split(separator: "/").map(String.init) ?? []
        let data = HistoryData(model: model, appID: parts.count >= 2 ? parts[1] : nil)
        guard let totals = data.totals else {
            print("ShareImageCheck: no costs with a start month")
            exit(1)
        }
        let months = totals.months(.all)
        let content = CostShareContent(
            data: data, totals: totals, months: months,
            mode: parts.count >= 3 && parts[2] == "total" ? .total : .month,
            month: totals.latestSpent(in: months)
        )
        let look = value(after: "-shareLook")
        let png = look == "all"
            ? CostShareRenderer.png(gallery(content))
            : CostShareRenderer.png(content, look: look == "card" ? .card : .wide)
        guard let png else {
            print("ShareImageCheck: render failed")
            exit(1)
        }
        // Copy goes to a private board, never the user's clipboard: one item with PNG and TIFF.
        let board = NSPasteboard(name: NSPasteboard.Name("orbit.shareCheck"))
        CostShareRenderer.copy(png, to: board)
        let types = board.pasteboardItems?.map { $0.types.map(\.rawValue) } ?? []
        print("Copy check: \(types.count) item(s), types \(types)")
        board.releaseGlobally()
        do {
            try png.write(to: URL(filePath: path))
            print("Share image written to \(path)")
            exit(0)
        } catch {
            print("ShareImageCheck: \(error.localizedDescription)")
            exit(1)
        }
    }

    private static func gallery(_ content: CostShareContent) -> some View {
        HStack(alignment: .top, spacing: 40) {
            ForEach(CostShareLook.allCases, id: \.self) { look in
                VStack(alignment: .leading, spacing: 14) {
                    Text(String(describing: look).uppercased())
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(.white)
                    CostShareImage(content: content, look: look)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .padding(40)
        .background(Color(hex: 0x2A2D35))
    }

    private static func value(after name: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
}
#endif
