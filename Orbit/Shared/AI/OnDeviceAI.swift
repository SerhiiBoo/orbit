import Foundation
import FoundationModels

/// Apple's on-device model for the two small jobs Orbit gives it: sorting links into groups and
/// writing one line over "Since you looked". Nothing leaves the Mac and nothing is billed.
/// Every answer may be nil (no Apple Intelligence on this Mac, model still downloading, a refusal);
/// callers keep what they already show. Calls run one at a time.
actor OnDeviceAI {
    static let shared = OnDeviceAI()

    /// Checked on every call: the model can download, switch off or sleep while Orbit runs.
    nonisolated static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    /// One category per link, by its position in `links`. Links the model skipped or answered
    /// with a name not in the list are left out.
    func categorize(_ links: [(title: String, address: String)]) async -> [Int: LinkCategory] {
        guard !links.isEmpty, Self.isAvailable else { return [:] }
        let session = LanguageModelSession(instructions: Self.categoryInstructions)
        let list = links.enumerated()
            .map { index, link in "\(index + 1). \(link.title) — \(link.address)" }
            .joined(separator: "\n")
        do {
            let answer = try await session.respond(to: "Sort these links:\n" + list, generating: LinkLabels.self)
            var result: [Int: LinkCategory] = [:]
            for label in answer.content.labels {
                let index = label.number - 1
                guard links.indices.contains(index), let category = LinkCategory(title: label.category) else { continue }
                result[index] = category
            }
            return result
        } catch {
            return [:]
        }
    }

    /// One plain sentence over what changed in an app, or nil.
    func summarize(app: String, lines: [String]) async -> String? {
        guard lines.count >= 2, Self.isAvailable else { return nil }
        let session = LanguageModelSession(instructions: Self.summaryInstructions)
        let prompt = "App: \(app)\nWhat changed:\n" + lines.map { "- \($0)" }.joined(separator: "\n")
        do {
            let answer = try await session.respond(to: prompt)
            let clean = Self.cleanSentence(answer.content)
            #if DEBUG
            if clean == nil { print("OnDeviceAI summary discarded: \(answer.content)") }
            #endif
            return clean
        } catch {
            #if DEBUG
            print("OnDeviceAI summary failed: \(error)")
            #endif
            return nil
        }
    }

    /// One line for the Overview: what waits on Serhii first, then what got done lately.
    func brief(needsYou: [String], done: [String]) async -> String? {
        guard !needsYou.isEmpty || !done.isEmpty, Self.isAvailable else { return nil }
        let session = LanguageModelSession(instructions: Self.briefInstructions)
        let prompt = "Waiting on you:\n" + (needsYou.isEmpty ? "- nothing" : needsYou.map { "- \($0)" }.joined(separator: "\n"))
            + "\nDone lately:\n" + (done.isEmpty ? "- nothing" : done.map { "- \($0)" }.joined(separator: "\n"))
        do {
            let answer = try await session.respond(to: prompt, generating: BriefLine.self)
            let waiting = needsYou.isEmpty ? nil : Self.cleanSentence(answer.content.waiting, limit: 60)
            let done = done.isEmpty ? nil : Self.cleanSentence(answer.content.done, limit: 50)
            let parts = [waiting, done.map { "done: " + $0 }].compactMap { $0 }
            #if DEBUG
            if parts.isEmpty { print("OnDeviceAI brief discarded: \(answer.content)") }
            #endif
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        } catch {
            #if DEBUG
            print("OnDeviceAI brief failed: \(error)")
            #endif
            return nil
        }
    }

    private static let briefInstructions = """
        You write a very short morning brief for a developer who runs several side-project apps.
        Summarize; never copy the lines. Keep app names and version numbers exactly as written.
        Never add facts. No quotes, no lists, no full stop at the end.
        """

    private static let categoryInstructions = """
        You sort the links of a software side project into groups.
        Groups: \(LinkCategory.allCases.map(\.title).joined(separator: ", ")).
        Store: App Store Connect, TestFlight, Google Play, in-app purchase and payment dashboards.
        Backend: servers, databases, hosting, email sending, cloud consoles.
        Design: mockups, design systems, artifacts, Figma.
        Docs: specs, guides, help pages, notes, plans.
        Analytics: usage analytics, crash reports, search console.
        Site: the project's own website and its pages (privacy, support).
        Code: source repositories.
        Other: anything else.
        Give every link exactly one group.
        """

    private static let summaryInstructions = """
        You summarize recent changes to a software side project for its developer.
        Write a headline of at most 8 words that tells the overall progress, like a status line.
        Do not copy whole lines. Keep names and version numbers exactly as written.
        Never add facts, numbers or names that are not in the lines.
        No quotes, no lists, no greeting, no full stop at the end.
        """

    /// The model's answer is not trusted to be one sentence: take the first line, drop quotes and
    /// bullets, and throw away anything too long rather than cut it in half.
    private static func cleanSentence(_ raw: String, limit: Int = 70) -> String? {
        let firstLine = raw.split(whereSeparator: \.isNewline).first.map(String.init) ?? raw
        var text = firstLine.trimmingCharacters(in: .whitespaces)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'“”«»-•* "))
        if text.hasPrefix("Summary:") { text = String(text.dropFirst(8)).trimmingCharacters(in: .whitespaces) }
        while text.hasSuffix(".") { text.removeLast() }
        guard !text.isEmpty, text.count <= limit else { return nil }
        return text
    }
}

@Generable
struct BriefLine {
    @Guide(description: "At most 7 words: the most important thing waiting on the developer, with its app name, e.g. 'Vivi needs the Business setup'")
    var waiting: String
    @Guide(description: "At most 6 words: what was done lately, e.g. 'Orbit 0.4.0 and Vivi 0.102.1 shipped'")
    var done: String
}

@Generable
struct LinkLabels {
    @Guide(description: "One entry for every link, by its number")
    var labels: [LinkLabel]
}

@Generable
struct LinkLabel {
    @Guide(description: "The link's number from the list")
    var number: Int
    @Guide(.anyOf(LinkCategory.allCases.map(\.title)))
    var category: String
}
