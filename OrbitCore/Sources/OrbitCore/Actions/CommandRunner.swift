import Foundation
import Observation

/// Runs one card action at a time: `/bin/zsh -ic "<run>"` in the repo folder, stdin closed,
/// stdout and stderr merged and streamed into `output`.
@MainActor
@Observable
public final class CommandRunner {
    public enum State: Equatable, Sendable {
        case idle
        case running(lastLine: String)
        case finished(ok: Bool, tail: [String])
    }

    public private(set) var state: State = .idle
    public private(set) var output = ""
    /// The action of the current or last run.
    public private(set) var action: CardAction?
    /// The folder of the current or last run, expanded.
    public private(set) var folder: String?
    /// Called once a started process has exited.
    @ObservationIgnored public var onEnd: (@MainActor () -> Void)?

    private var process: Process?
    /// Each run gets a new number, so late callbacks from an earlier run are ignored.
    private var generation = 0
    private var stopped = false

    static let tailCount = 6
    /// Output kept in memory; older text is dropped from the front.
    static let outputLimit = 512 * 1024
    /// Grace period for the last pipe reads after the process exits.
    nonisolated static let drainDelay: TimeInterval = 0.15

    public init() {}

    public var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    public func run(_ action: CardAction, repo: String) {
        guard !isRunning else { return }
        generation += 1
        let current = generation
        let path = (repo as NSString).expandingTildeInPath
        self.action = action
        folder = path
        output = ""
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue else {
            finish(ok: false, message: "Folder not found: \(path)")
            return
        }
        let process = Process()
        process.executableURL = URL(filePath: "/bin/zsh")
        // Interactive, so `.zshrc` loads the user's shell functions (`pets`).
        process.arguments = ["-ic", action.run]
        process.currentDirectoryURL = URL(filePath: path)
        // Nothing answers a prompt: a tool that asks a question reads end of file and fails.
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.append(data, generation: current) }
            }
        }
        // Finished on exit, not on end of file: a child left behind may keep the pipe open.
        process.terminationHandler = { [weak self] ended in
            let status = ended.terminationReason == .exit ? ended.terminationStatus : nil
            DispatchQueue.main.asyncAfter(deadline: .now() + CommandRunner.drainDelay) {
                MainActor.assumeIsolated {
                    pipe.fileHandleForReading.readabilityHandler = nil
                    try? pipe.fileHandleForReading.close()
                    self?.ended(status: status, generation: current)
                }
            }
        }
        do {
            try process.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            finish(ok: false, message: "Couldn't start: \(error.localizedDescription)")
            return
        }
        // The parent's copy of the write end must close, or end of file never comes.
        try? pipe.fileHandleForWriting.close()
        self.process = process
        stopped = false
        state = .running(lastLine: "")
    }

    /// Ends this runner's own shell and the commands it started, nothing else.
    public func stop() {
        guard isRunning, let process, process.isRunning else { return }
        stopped = true
        let pid = process.processIdentifier
        // The shell leads its own process group. An interactive zsh ignores SIGTERM and would go on
        // with the rest of the command line once its current child dies, so it is killed first.
        guard getpgid(pid) == pid else {
            process.terminate()
            return
        }
        kill(pid, SIGKILL)
        killpg(pid, SIGTERM)
    }

    /// Back to the action buttons after a finished run.
    public func reset() {
        guard !isRunning else { return }
        state = .idle
    }

    #if DEBUG
    /// A fake state for screenshots; starts no process.
    public func showDemo(_ action: CardAction, folder: String, state: State, output: String) {
        self.action = action
        self.folder = folder
        self.state = state
        self.output = output
    }
    #endif

    private func append(_ data: Data, generation: Int) {
        guard generation == self.generation else { return }
        output += String(decoding: data, as: UTF8.self)
        if output.utf8.count > CommandRunner.outputLimit {
            output = String(output.suffix(CommandRunner.outputLimit / 2))
        }
        if isRunning, let last = CommandRunner.lines(output).last {
            state = .running(lastLine: last)
        }
    }

    private func ended(status: Int32?, generation: Int) {
        guard generation == self.generation else { return }
        process = nil
        let ok = !stopped && status == 0
        if stopped {
            output += "Stopped.\n"
        } else if let status, status != 0 {
            output += "Exited with status \(status).\n"
        } else if status == nil {
            output += "Ended by a signal.\n"
        }
        state = .finished(ok: ok, tail: Array(CommandRunner.lines(output).suffix(CommandRunner.tailCount)))
        onEnd?()
    }

    private func finish(ok: Bool, message: String) {
        output = message + "\n"
        process = nil
        state = .finished(ok: ok, tail: [message])
    }

    /// Non-empty lines; a progress line redrawn with `\r` counts by its newest text.
    static func lines(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let shown = line.split(separator: "\r").last.map(String.init) ?? ""
            let trimmed = shown.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
    }
}
