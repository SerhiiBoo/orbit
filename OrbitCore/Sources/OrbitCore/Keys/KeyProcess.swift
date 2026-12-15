import Foundation

/// Runs a tool for the Keys section. Values go in through stdin or a 0600 file, never as arguments,
/// and nothing the tool prints reaches the screen before `KeyProcess.reason` scrubs it.
enum KeyProcess {
    struct Output: Sendable {
        var status: Int32
        var stdout: String
        var stderr: String
    }

    private static let ignoreBrokenPipe: Void = { _ = signal(SIGPIPE, SIG_IGN) }()

    static let supabaseCandidates = ["/opt/homebrew/bin/supabase", "/usr/local/bin/supabase"]

    static var supabase: URL? {
        supabaseCandidates.first { FileManager.default.isExecutableFile(atPath: $0) }.map { URL(filePath: $0) }
    }

    /// Runs and waits up to `timeout` seconds. Nil when it couldn't start or ran too long.
    static func run(
        _ executable: URL, _ arguments: [String], stdin: Data? = nil, folder: String? = nil, timeout: TimeInterval = 90
    ) -> Output? {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        if let folder { process.currentDirectoryURL = URL(filePath: folder) }
        var environment = ProcessInfo.processInfo.environment
        // A Finder-started app has a short PATH; the CLI may look for docker or git.
        environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        environment["SUPABASE_YES"] = "1"
        environment["NO_COLOR"] = "1"
        process.environment = environment
        let input = Pipe()
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = stdin == nil ? FileHandle.nullDevice : input
        process.standardOutput = output
        process.standardError = errors
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        let collected = Collected()
        let reading = DispatchGroup()
        for (pipe, isError) in [(output, false), (errors, true)] {
            reading.enter()
            DispatchQueue.global().async {
                let data = (try? pipe.fileHandleForReading.readToEnd()) ?? Data()
                collected.set(data, isError: isError)
                reading.leave()
            }
        }
        do {
            try process.run()
        } catch {
            return nil
        }
        if let stdin {
            // A tool that exits before reading stdin would otherwise end Orbit with SIGPIPE.
            _ = ignoreBrokenPipe
            try? input.fileHandleForWriting.write(contentsOf: stdin)
            try? input.fileHandleForWriting.close()
        }
        if exited.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            return nil
        }
        _ = reading.wait(timeout: .now() + 2)
        return Output(status: process.terminationStatus, stdout: collected.text(isError: false), stderr: collected.text(isError: true))
    }

    private final class Collected: @unchecked Sendable {
        private let lock = NSLock()
        private var out = Data()
        private var err = Data()

        func set(_ data: Data, isError: Bool) {
            lock.withLock { if isError { err = data } else { out = data } }
        }

        func text(isError: Bool) -> String {
            lock.withLock { String(decoding: isError ? err : out, as: UTF8.self) }
        }
    }

    /// One short line on why a run failed, with every secret and its encodings taken out.
    static func reason(_ output: Output?, hiding secrets: [String]) -> String {
        guard let output else { return "the tool didn't start or took too long" }
        let lines = (output.stderr + "\n" + output.stdout)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { line in
                !line.isEmpty && !line.hasPrefix("A new version of Supabase CLI") && !line.hasPrefix("We recommend updating")
                    && !line.hasPrefix("Target: ") && !line.hasPrefix("Try rerunning")
            }
        var line = lines.first { $0.localizedCaseInsensitiveContains("error") } ?? lines.last ?? "exit \(output.status)"
        line = scrub(line, hiding: secrets)
        return line.count > 160 ? String(line.prefix(160)) + "…" : line
    }

    static func scrub(_ text: String, hiding secrets: [String]) -> String {
        var text = text
        for secret in secrets where secret.count >= 4 {
            let forms = [secret, Data(secret.utf8).base64EncodedString(), KeyFiles.envQuoted(secret)]
            for form in forms { text = text.replacingOccurrences(of: form, with: "•••") }
            for line in secret.components(separatedBy: .newlines) where line.count >= 8 {
                text = text.replacingOccurrences(of: line, with: "•••")
            }
        }
        return text
    }
}
