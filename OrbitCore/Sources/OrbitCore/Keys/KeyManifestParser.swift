import Foundation

/// Reads `secrets.yml`. Agents edit this file, so it takes a small strict part of YAML and refuses
/// everything else, and every name, ref and path is checked before Orbit pushes anything.
///
/// `expires: 2027-03-31` on a key is optional: the last day it works. A date that can't be read
/// shows as a warning on that key; it doesn't refuse the file.
public enum KeyManifestParser {
    public static func parse(_ text: String) throws(KeyManifestError) -> KeyManifest {
        var reader = Reader()
        for (index, raw) in text.components(separatedBy: .newlines).enumerated() {
            try reader.read(raw, line: index + 1)
        }
        try reader.closeEntry()
        guard reader.sawKeys else { throw KeyManifestError(line: nil, "no `keys:` list") }
        let manifest = KeyManifest(supabase: reader.supabase, keys: reader.keys)
        try validate(manifest)
        return manifest
    }

    // MARK: Reading

    private struct Entry {
        var line: Int
        var fields: [String: (value: String, line: Int)] = [:]
        var targets: [(text: String, line: Int)] = []
    }

    private struct Reader {
        var supabase: String?
        var keys: [KeySpec] = []
        var sawKeys = false
        var entry: Entry?
        var entryIndent: Int?
        var inTargets = false

        mutating func read(_ raw: String, line: Int) throws(KeyManifestError) {
            guard !raw.contains("\t") else { throw KeyManifestError(line: line, "use spaces, not tabs") }
            let indent = raw.prefix { $0 == " " }.count
            let body = raw.dropFirst(indent)
            if body.isEmpty || body.hasPrefix("#") { return }
            if indent == 0, !body.hasPrefix("- ") {
                try topLevel(String(body), line: line)
                return
            }
            guard sawKeys else { throw KeyManifestError(line: line, "keys go under `keys:`") }
            if body.hasPrefix("- ") {
                try item(String(body.dropFirst(2)), indent: indent, line: line)
            } else {
                guard entry != nil, let entryIndent, indent > entryIndent else {
                    throw KeyManifestError(line: line, "unexpected indent")
                }
                try field(String(body), line: line)
            }
        }

        mutating func topLevel(_ body: String, line: Int) throws(KeyManifestError) {
            let (key, value) = try KeyManifestParser.pair(body, line: line)
            switch key {
            case "supabase":
                guard !value.isEmpty else { throw KeyManifestError(line: line, "`supabase:` needs a project ref") }
                supabase = value
            case "keys":
                guard value.isEmpty, !sawKeys else { throw KeyManifestError(line: line, "one `keys:` list, items on the lines below") }
                sawKeys = true
            default:
                throw KeyManifestError(line: line, "unknown setting `\(key)`")
            }
        }

        mutating func item(_ rest: String, indent: Int, line: Int) throws(KeyManifestError) {
            if entryIndent == nil || indent == entryIndent {
                try closeEntry()
                entryIndent = indent
                entry = Entry(line: line)
                inTargets = false
                try field(rest, line: line)
            } else if inTargets, let entryIndent, indent > entryIndent {
                entry?.targets.append((KeyManifestParser.unquote(rest), line))
            } else {
                throw KeyManifestError(line: line, "list item out of place")
            }
        }

        mutating func field(_ body: String, line: Int) throws(KeyManifestError) {
            let (key, value) = try KeyManifestParser.pair(body, line: line)
            guard KeyManifestParser.fieldNames.contains(key) else {
                throw KeyManifestError(line: line, "unknown field `\(key)`")
            }
            guard entry?.fields[key] == nil, !(key == "targets" && entry?.targets.isEmpty == false) else {
                throw KeyManifestError(line: line, "`\(key)` given twice")
            }
            if key == "targets" {
                guard value.isEmpty else { throw KeyManifestError(line: line, "targets go on the lines below, one `- ` each") }
                inTargets = true
            } else {
                inTargets = false
                entry?.fields[key] = (value, line)
            }
        }

        mutating func closeEntry() throws(KeyManifestError) {
            guard let entry else { return }
            keys.append(try KeyManifestParser.spec(entry, supabase: supabase))
            self.entry = nil
        }
    }

    static let fieldNames: Set<String> = ["name", "kind", "targets", "source", "how", "value", "bytes", "file", "shared", "expires"]

    /// `key: value`, with quotes and a trailing ` # comment` taken off the value.
    static func pair(_ body: String, line: Int) throws(KeyManifestError) -> (String, String) {
        guard let colon = body.firstIndex(of: ":") else { throw KeyManifestError(line: line, "expected `name: value`") }
        let key = body[..<colon].trimmingCharacters(in: .whitespaces)
        let rest = body[body.index(after: colon)...]
        guard rest.isEmpty || rest.first == " " else { throw KeyManifestError(line: line, "expected a space after `:`") }
        return (key, unquote(String(rest)))
    }

    static func unquote(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        for quote in ["\"", "'"] where trimmed.count >= 2 && trimmed.hasPrefix(quote) && trimmed.hasSuffix(quote) {
            return String(trimmed.dropFirst().dropLast())
        }
        let bare = trimmed.range(of: " #").map { String(trimmed[..<$0.lowerBound]) } ?? trimmed
        return bare.trimmingCharacters(in: .whitespaces)
    }

    // MARK: Building

    private static func spec(_ entry: Entry, supabase: String?) throws(KeyManifestError) -> KeySpec {
        func value(_ key: String) -> String? { entry.fields[key]?.value }
        guard let name = value("name"), !name.isEmpty else { throw KeyManifestError(line: entry.line, "a key needs `name:`") }
        guard let kindText = value("kind"), let kind = KeySpec.Kind(rawValue: kindText) else {
            throw KeyManifestError(line: entry.fields["kind"]?.line ?? entry.line, "\(name): `kind:` is manual, generated or fixed")
        }
        var targets: [KeyTarget] = []
        for target in entry.targets {
            targets.append(try self.target(target.text, keyName: name, supabase: supabase, line: target.line))
        }
        var source: URL?
        if let text = value("source") {
            guard let url = URL(string: text), url.scheme == "https", url.host() != nil else {
                throw KeyManifestError(line: entry.fields["source"]?.line, "\(name): `source:` must be an https link")
            }
            source = url
        }
        var bytes = 48
        if let text = value("bytes") {
            guard let count = Int(text), (16...256).contains(count) else {
                throw KeyManifestError(line: entry.fields["bytes"]?.line, "\(name): `bytes:` is a number from 16 to 256")
            }
            bytes = count
        }
        var isFile = false
        if let text = value("file") {
            guard text == "true" || text == "false" else {
                throw KeyManifestError(line: entry.fields["file"]?.line, "\(name): `file:` is true or false")
            }
            isFile = text == "true"
        }
        return KeySpec(
            name: name, kind: kind, targets: targets, source: source, how: value("how"),
            value: value("value"), bytes: bytes, isFile: isFile, shared: value("shared"),
            expires: value("expires").map(KeyExpiry.init)
        )
    }

    private static func target(_ text: String, keyName: String, supabase: String?, line: Int) throws(KeyManifestError) -> KeyTarget {
        let parts = text.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        let kind = parts[0]
        let argument = parts.count > 1 ? parts[1] : ""
        func needsRef() throws(KeyManifestError) -> String {
            guard let supabase else { throw KeyManifestError(line: line, "`\(kind)` needs `supabase: <project ref>` at the top") }
            return supabase
        }
        switch kind {
        case "supabase-secret":
            return .supabaseSecret(ref: argument.isEmpty ? try needsRef() : argument)
        case "supabase-vault":
            return .supabaseVault(ref: try needsRef(), name: argument.isEmpty ? keyName : argument)
        case "env-file":
            guard !argument.isEmpty else { throw KeyManifestError(line: line, "`env-file:` needs a path in the repo") }
            return .envFile(path: argument, key: keyName)
        case "xcconfig":
            guard !argument.isEmpty else { throw KeyManifestError(line: line, "`xcconfig:` needs a path in the repo") }
            let pieces = argument.split(separator: ":", maxSplits: 1).map(String.init)
            return .xcconfig(path: pieces[0], key: pieces.count > 1 ? pieces[1] : keyName)
        default:
            throw KeyManifestError(line: line, "unknown target `\(kind)`")
        }
    }

    // MARK: Checks

    static func validate(_ manifest: KeyManifest) throws(KeyManifestError) {
        if let ref = manifest.supabase, !isRef(ref) {
            throw KeyManifestError(line: nil, "`supabase:` is not a project ref (20 lowercase letters)")
        }
        var names = Set<String>()
        // Two keys writing the same Vault entry or file setting would overwrite each other.
        var places = Set<String>()
        for key in manifest.keys {
            try validate(key)
            guard names.insert(key.name).inserted else { throw KeyManifestError(line: nil, "\(key.name) is listed twice") }
            for target in key.targets {
                let place: String = switch target {
                case .supabaseSecret(let ref): "secret \(ref) \(key.name)"
                case .supabaseVault(let ref, let name): "vault \(ref) \(name)"
                case .envFile(let path, let name), .xcconfig(let path, let name): "file \(path.lowercased()) \(name)"
                }
                guard places.insert(place).inserted else {
                    throw KeyManifestError(line: nil, "\(key.name): another key already goes to \(target.label)")
                }
            }
        }
    }

    private static func validate(_ key: KeySpec) throws(KeyManifestError) {
        let name = key.name
        func fail(_ message: String) -> KeyManifestError { KeyManifestError(line: nil, "\(name): \(message)") }
        guard matches(name, "^[A-Za-z][A-Za-z0-9_]{0,63}$") else { throw fail("names use letters, digits and _") }
        guard !key.targets.isEmpty else { throw fail("needs at least one target") }
        switch key.kind {
        case .fixed:
            guard let value = key.value, !value.isEmpty else { throw fail("a fixed key needs `value:`") }
            guard !key.isFile else { throw fail("a fixed key can't be a file") }
        case .manual, .generated:
            guard key.value == nil else { throw fail("only fixed keys carry a `value:`; secrets live in the Keychain") }
        }
        if let shared = key.shared, !matches(shared, "^[a-z0-9][a-z0-9-]{0,39}$") {
            throw fail("`shared:` uses lowercase letters, digits and -")
        }
        for target in key.targets {
            try validate(target, fail: fail)
            // Supabase keeps SUPABASE_ secret names for itself.
            if case .supabaseSecret = target, name.uppercased().hasPrefix("SUPABASE_") {
                throw fail("SUPABASE_ names are Supabase's own")
            }
        }
        if key.targets.count != Set(key.targets).count { throw fail("a target is listed twice") }
    }

    private static func validate(_ target: KeyTarget, fail: (String) -> KeyManifestError) throws(KeyManifestError) {
        switch target {
        case .supabaseSecret(let ref):
            guard isRef(ref) else { throw fail("`supabase-secret` ref is not a project ref") }
        case .supabaseVault(_, let vaultName):
            guard matches(vaultName, "^[A-Za-z0-9_]{1,63}$") else { throw fail("Vault names use letters, digits and _") }
        case .envFile(let path, let key), .xcconfig(let path, let key):
            guard isRepoPath(path) else { throw fail("`\(path)` must be a path inside the repo") }
            guard matches(key, "^[A-Za-z_][A-Za-z0-9_]{0,63}$") else { throw fail("`\(key)` is not a setting name") }
        }
    }

    static func isRef(_ text: String) -> Bool { matches(text, "^[a-z]{20}$") }

    /// Relative, no `..`, not inside `.git`, no `~` or `$`.
    static func isRepoPath(_ path: String) -> Bool {
        guard !path.isEmpty, !path.hasPrefix("/"), !path.hasPrefix("~"), !path.contains("$"), !path.contains("\\") else { return false }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        // APFS ignores case, so `.GIT` is the same folder.
        return !parts.contains { $0.isEmpty || $0 == ".." || $0 == "." || $0.lowercased() == ".git" }
    }

    static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }
}
