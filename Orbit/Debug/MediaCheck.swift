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

        // Copy writes one clipboard item with the file and the picture, on a private board.
        if let image = MediaFolder.scan(root: root, cardID: "vivi").first(where: { $0.url.pathExtension == "jpg" }) {
            let board = NSPasteboard(name: NSPasteboard.Name("app.orbit.mediaCheck"))
            MediaActions.copy(image, to: board)
            let types = board.pasteboardItems?.first?.types ?? []
            check(board.pasteboardItems?.count == 1, "copy puts one item on the clipboard (got \(board.pasteboardItems?.count ?? 0))")
            check(types.contains(.fileURL) && types.contains(.png), "the item holds the file and a PNG")
            board.releaseGlobally()
        }

        // Selection: ⇧ range, ⌘ toggle, gone images dropped; copying several puts one item each.
        let list = MediaFolder.scan(root: root, cardID: "vivi")
        if list.count >= 5 {
            let ranged = MediaSelection().toggling(list[1]).extending(to: list[4], in: list)
            check(ranged.items(in: list) == Array(list[1...4]), "⇧ picks the range 2…5")
            let toggled = ranged.toggling(list[2])
            check(toggled.count == 3 && !toggled.contains(list[2]), "⌘ unpicks one")
            check(toggled.keeping(Array(list.prefix(3))).count == 1, "images gone from the folder leave the selection")
            let board = NSPasteboard(name: NSPasteboard.Name("app.orbit.mediaCheck"))
            MediaActions.copy(ranged.items(in: list), to: board)
            check(board.pasteboardItems?.count == 4, "copying 4 picked images puts 4 items (got \(board.pasteboardItems?.count ?? 0))")
            board.releaseGlobally()
        }

        // Trash and Undo on one throwaway image, in `-trashRoot <folder>` (e.g. iCloud Drive) or the seed folder.
        let trashBase = UserDefaults.standard.string(forKey: "trashRoot").map { URL(filePath: $0) } ?? root
        let probe = trashBase.appending(path: ".orbit-check")
        try? files.createDirectory(at: probe, withIntermediateDirectories: true)
        try? png.write(to: probe.appending(path: "trash-me.png"))
        if let first = MediaFolder.scan(root: trashBase, cardID: ".orbit-check").first {
            var copy: URL?
            var failure: Error?
            var done = false
            Snapshot.pump(timeout: 10) {
                do { copy = try await MediaActions.trash(first) } catch { failure = error }
                done = true
            }
            let path = first.url.path(percentEncoded: false)
            check(done && copy != nil && !files.fileExists(atPath: path), "trash moves the image out of \(trashBase.path()) \(failure.map { "(\($0.localizedDescription))" } ?? "")")
            if let copy { try? MediaActions.putBack(copy, to: first.url) }
            check(files.fileExists(atPath: path), "undo puts it back")
        } else {
            check(false, "no throwaway image in \(probe.path())")
        }
        try? files.removeItem(at: probe)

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
