import AppKit
import OrbitCore
import SwiftUI

/// Finds each app's real icon: the installed Mac app in /Applications first, then the largest
/// light PNG in the repo's `AppIcon.appiconset`. Looked up once per app, off the main thread.
@MainActor @Observable
final class AppIcons {
    static let shared = AppIcons()

    struct Found {
        let image: NSImage
        /// iOS icons are full squares; Mac icons already carry their own shape and margin.
        let needsMask: Bool
    }

    private var found: [String: Found] = [:]
    private var asked: Set<String> = []

    func icon(for card: Card) -> Found? {
        if !asked.contains(card.id) {
            asked.insert(card.id)
            let name = card.name
            let repo = AppIcons.repoPath(card)
            #if DEBUG
            // A snapshot draws once, so it can't wait for the lookup.
            if LaunchOptions.current.snapshotPath != nil {
                found[card.id] = AppIcons.lookUp(name: name, repo: repo)
                return found[card.id]
            }
            #endif
            Task.detached(priority: .utility) {
                let result = AppIcons.lookUp(name: name, repo: repo)
                await MainActor.run { if let result { AppIcons.shared.found[card.id] = result } }
            }
        }
        return found[card.id]
    }

    private static func repoPath(_ card: Card) -> String? {
        #if DEBUG
        // Seed cards point at scratch repos; their icons are read from the real project folder (read only).
        if LaunchOptions.current.seed {
            return NSString(string: "~/code/Workspace/AI-projects/\(card.id)").expandingTildeInPath
        }
        #endif
        return card.repo.map { NSString(string: $0).expandingTildeInPath }
    }

    nonisolated private static func lookUp(name: String, repo: String?) -> Found? {
        if let app = installedApp(named: name) {
            return Found(image: NSWorkspace.shared.icon(forFile: app), needsMask: false)
        }
        guard let repo, let png = iconPNG(in: repo), let image = NSImage(contentsOfFile: png), !isBlank(image) else { return nil }
        return Found(image: image, needsMask: true)
    }

    /// A placeholder icon of one flat colour (a template's blank PNG) counts as no icon.
    nonisolated private static func isBlank(_ image: NSImage) -> Bool {
        guard let data = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: data),
              bitmap.pixelsWide > 8, bitmap.pixelsHigh > 8 else { return false }
        let first = bitmap.colorAt(x: 0, y: 0)
        let steps = 12
        for row in 0..<steps {
            for column in 0..<steps {
                let x = column * (bitmap.pixelsWide - 1) / (steps - 1)
                let y = row * (bitmap.pixelsHigh - 1) / (steps - 1)
                guard let color = bitmap.colorAt(x: x, y: y), let first else { return false }
                let difference = abs(color.redComponent - first.redComponent) + abs(color.greenComponent - first.greenComponent)
                    + abs(color.blueComponent - first.blueComponent)
                if difference > 0.06 { return false }
            }
        }
        return true
    }

    nonisolated private static func installedApp(named name: String) -> String? {
        let apps = (try? FileManager.default.contentsOfDirectory(atPath: "/Applications")) ?? []
        let match = apps.first { $0.lowercased() == name.lowercased() + ".app" }
        return match.map { "/Applications/" + $0 }
    }

    /// The biggest light icon in an `AppIcon.appiconset`, skipping watch sets and dark or tinted variants.
    nonisolated private static func iconPNG(in repo: String) -> String? {
        let skip: Set<String> = ["DerivedData", "build", ".git", "node_modules", "Pods", ".claude", ".build"]
        guard let walker = FileManager.default.enumerator(atPath: repo) else { return nil }
        var sets: [String] = []
        while let path = walker.nextObject() as? String {
            let last = (path as NSString).lastPathComponent
            if skip.contains(last) || walker.level > 6 {
                walker.skipDescendants()
                continue
            }
            if last == "AppIcon.appiconset" {
                sets.append(repo + "/" + path)
                walker.skipDescendants()
            }
        }
        let set = sets.first { !$0.lowercased().contains("watch") } ?? sets.first
        guard let set, let files = try? FileManager.default.contentsOfDirectory(atPath: set) else { return nil }
        let light = files.filter { file in
            let lower = file.lowercased()
            return lower.hasSuffix(".png") && !lower.contains("dark") && !lower.contains("tinted")
        }
        let sized = light.map { file -> (String, Int) in
            let path = set + "/" + file
            let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int) ?? 0
            return (path, size)
        }
        return sized.max { $0.1 < $1.1 }?.0
    }
}

/// The app's icon, or its accent dot when it has none.
struct AppIconView: View {
    let card: Card
    var size: CGFloat = 20

    var body: some View {
        if let icon = AppIcons.shared.icon(for: card) {
            if icon.needsMask {
                Image(nsImage: icon.image).resizable().interpolation(.high)
                    .frame(width: size * 0.82, height: size * 0.82)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.82 * 0.225, style: .continuous))
                    .frame(width: size, height: size)
            } else {
                Image(nsImage: icon.image).resizable().interpolation(.high).frame(width: size, height: size)
            }
        } else {
            Circle().fill(Color(cardAccent: card.accent)).frame(width: size * 0.4, height: size * 0.4)
                .frame(width: size, height: size)
        }
    }
}
