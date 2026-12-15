import Foundation

/// Supabase through its CLI. Secrets go in from a 0600 temp file that is deleted right after;
/// Vault SQL goes in on stdin with the value base64 encoded. Reads return names and SHA-256
/// digests only: Supabase lists a secret's SHA-256, and Orbit writes its own into each Vault
/// entry's description.
enum KeySupabase {
    static func common(ref: String, repo: String) -> [String] {
        ["--remote=\(ref)", "--workdir", (repo as NSString).expandingTildeInPath, "--agent", "no", "--yes"]
    }

    /// NAME → SHA-256 of each Edge Function secret; nil when the list couldn't be read.
    static func secretDigests(ref: String, repo: String) -> Result<[String: String], KeyFiles.Failure> {
        guard let cli = KeyProcess.supabase else { return .failure(.init(reason: "supabase CLI not found")) }
        let output = KeyProcess.run(cli, ["secrets", "list", "-o", "json"] + common(ref: ref, repo: repo), timeout: 30)
        guard let output, output.status == 0, let json = jsonPart(output.stdout, open: "[") else {
            return .failure(.init(reason: KeyProcess.reason(output, hiding: [])))
        }
        struct Row: Decodable { let name: String; let value: String }
        guard let rows = try? JSONDecoder().decode([Row].self, from: Data(json.utf8)) else {
            return .failure(.init(reason: "unexpected answer from supabase secrets list"))
        }
        return .success(Dictionary(rows.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first }))
    }

    static let descriptionPrefix = "orbit sha256:"

    /// Vault name → SHA-256 Orbit stored with it (nil for an entry made outside Orbit).
    static func vaultDigests(ref: String, repo: String) -> Result<[String: String?], KeyFiles.Failure> {
        guard let cli = KeyProcess.supabase else { return .failure(.init(reason: "supabase CLI not found")) }
        let sql = "select name, description from vault.secrets order by name;"
        let output = KeyProcess.run(
            cli, ["db", "query", "--read-only", "-f", "/dev/stdin", "-o", "json"] + common(ref: ref, repo: repo),
            stdin: Data(sql.utf8), timeout: 30
        )
        guard let output, output.status == 0, let rows = queryRows(output.stdout) else {
            return .failure(.init(reason: output?.status == 0 ? "unexpected answer from supabase db query" : KeyProcess.reason(output, hiding: [])))
        }
        var found: [String: String?] = [:]
        for row in rows {
            guard let name = row.name else { continue }
            let digest = row.description.flatMap { $0.hasPrefix(descriptionPrefix) ? String($0.dropFirst(descriptionPrefix.count)) : nil }
            found[name] = digest
        }
        return .success(found)
    }

    /// Sets the secrets in one call.
    static func setSecrets(_ values: [(name: String, value: String)], ref: String, repo: String) -> KeyFiles.Failure? {
        guard let cli = KeyProcess.supabase else { return .init(reason: "supabase CLI not found") }
        let text = values.map { KeyFiles.line($0.name, $0.value, format: .env) }.joined(separator: "\n") + "\n"
        let file = FileManager.default.temporaryDirectory.appending(path: "orbit-keys-\(UUID().uuidString).env")
        defer { unlink(file.path(percentEncoded: false)) }
        do {
            try KeyFiles.writePrivate(Data(text.utf8), to: file)
        } catch {
            return error
        }
        let output = KeyProcess.run(
            cli, ["secrets", "set", "--env-file", file.path(percentEncoded: false)] + common(ref: ref, repo: repo), timeout: 90
        )
        guard let output, output.status == 0 else {
            return .init(reason: KeyProcess.reason(output, hiding: values.map(\.value)))
        }
        return nil
    }

    /// Adds or updates each Vault entry, with Orbit's SHA-256 in its description.
    static func setVault(_ values: [(name: String, value: String)], ref: String, repo: String) -> KeyFiles.Failure? {
        guard let cli = KeyProcess.supabase else { return .init(reason: "supabase CLI not found") }
        let sql = values.map { vaultUpsert(name: $0.name, value: $0.value) }.joined(separator: "\n")
        let output = KeyProcess.run(
            cli, ["db", "query", "-f", "/dev/stdin", "-o", "json"] + common(ref: ref, repo: repo),
            stdin: Data(sql.utf8), timeout: 90
        )
        guard let output, output.status == 0 else {
            return .init(reason: KeyProcess.reason(output, hiding: values.map(\.value)))
        }
        return nil
    }

    /// The value travels base64 encoded, so no quote in it can end the SQL string. Names are
    /// checked by the manifest parser (letters, digits, _).
    static func vaultUpsert(name: String, value: String) -> String {
        let encoded = Data(value.utf8).base64EncodedString()
        let description = descriptionPrefix + KeyVault.sha256(value)
        return """
        do $orbit$
        declare
          secret_value text := convert_from(decode('\(encoded)', 'base64'), 'UTF8');
          found uuid;
        begin
          select id into found from vault.secrets where name = '\(name)';
          if found is null then
            perform vault.create_secret(secret_value, '\(name)', '\(description)');
          else
            perform vault.update_secret(found, secret_value, '\(name)', '\(description)');
          end if;
        end
        $orbit$;
        """
    }

    struct VaultRow: Decodable {
        let name: String?
        let description: String?
    }

    /// `db query -o json` answers a plain array with `--agent no` and `{"rows": […]}` in agent mode.
    static func queryRows(_ stdout: String) -> [VaultRow]? {
        let start = stdout.firstIndex { $0 == "[" || $0 == "{" }
        guard let start else { return nil }
        let data = Data(stdout[start...].utf8)
        if let rows = try? JSONDecoder().decode([VaultRow].self, from: data) { return rows }
        struct Answer: Decodable { let rows: [VaultRow] }
        return (try? JSONDecoder().decode(Answer.self, from: data))?.rows
    }

    /// The JSON in the CLI's stdout, from its first `[` or `{`.
    private static func jsonPart(_ text: String, open: Character) -> String? {
        guard let start = text.firstIndex(of: open) else { return nil }
        return String(text[start...])
    }
}
