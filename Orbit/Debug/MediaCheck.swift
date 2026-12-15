#if DEBUG
import AppKit
import OrbitCore

/// `-seed -mediaCheck`: drops several files and a folder through the same path the sheet uses,
/// into the seed media folder, and checks what landed. Then quits.
@MainActor
enum MediaCheck {
    static let source = URL(filePath: SeedFolder.scratchRoot + "orbit-media-check")

    static func run(_ model: AppModel) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        var ok = true
        func check(_ passed: Bool, _ label: String) {
            ok = ok && passed
            print("\(passed ? "OK" : "FAIL") \(label)")
        }
        let files = FileManager.default
        try? files.removeItem(at: source)
        let nested = source.appending(path: "folder/inner")
        try? files.createDirectory(at: nested, withIntermediateDirectories: true)
        let png = sample()
        let loose = ["a.png", "b.png", "c.png"].map { source.appending(path: $0) }
        let inFolder = [source.appending(path: "folder/d.png"), nested.appending(path: "e.png")]
        for url in loose + inFolder { try? png.write(to: url) }
        try? Data("not an image".utf8).write(to: source.appending(path: "folder/notes.txt"))

        let root = model.mediaRoot
        let target = MediaFolder.folder(root: root, cardID: "wimmo").appending(path: "Promo")
        let providers = (loose + [source.appending(path: "folder")]).compactMap { NSItemProvider(contentsOf: $0) }
        var result: Result<Int, Error>?
        MediaActions.drop(providers, into: "Promo", root: root, cardID: "wimmo") { result = $0 }
        Snapshot.pump(timeout: 10) { while result == nil { try? await Task.sleep(for: .milliseconds(50)) } }

        let landed = (try? files.contentsOfDirectory(atPath: target.path(percentEncoded: false))) ?? []
        if case .success(let count) = result { check(count == 5, "drop of 3 files + a folder adds 5 images (got \(count))") }
        else { check(false, "drop failed: \(String(describing: result))") }
        check(landed.count == 5 && !landed.contains("notes.txt"), "Promo holds the 5 images, no text file")

        let again = (try? MediaFolder.add(loose, category: "Promo", root: root, cardID: "wimmo")) ?? []
        check(again.map(\.lastPathComponent) == ["a 2.png", "b 2.png", "c 2.png"], "taken names get \" 2\"")
        check(MediaFolder.scan(root: root, cardID: "wimmo").count == 8, "scan sees all 8")
        check((try? MediaFolder.add(loose, category: "../x", root: root, cardID: "wimmo")) == nil, "a category with a slash is refused")

        // Trash and Undo, on a seed copy only.
        if let first = MediaFolder.scan(root: root, cardID: "wimmo").first {
            let trashed = try? MediaActions.trash(first)
            check(trashed != nil && !files.fileExists(atPath: first.url.path(percentEncoded: false)), "trash moves the image out")
            if let trashed { try? MediaActions.putBack(trashed, to: first.url) }
            check(files.fileExists(atPath: first.url.path(percentEncoded: false)), "undo puts it back")
        }

        try? files.removeItem(at: source)
        print(ok ? "== Media check passed" : "== Media check FAILED")
        fflush(stdout)
        exit(ok ? 0 : 1)
    }

    private static func sample() -> Data {
        let image = NSImage(size: NSSize(width: 4, height: 4))
        image.lockFocus()
        NSColor.orange.setFill()
        NSRect(x: 0, y: 0, width: 4, height: 4).fill()
        image.unlockFocus()
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return Data() }
        return rep.representation(using: .png, properties: [:]) ?? Data()
    }
}
#endif
