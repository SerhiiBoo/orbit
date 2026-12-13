import Foundation
import OrbitCore
import SwiftUI

/// The groups links are sorted into.
enum LinkCategory: String, CaseIterable, Sendable {
    case store, backend, design, docs, analytics, site, code, other

    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    init?(title: String) {
        self.init(rawValue: title.trimmingCharacters(in: .whitespaces).lowercased())
    }
}

/// Each link's group, kept on this Mac only; cards are never written. A group Serhii picks by hand
/// always wins. Until Apple's model has answered (or on a Mac without it) a keyword guess is shown.
@MainActor @Observable
final class LinkCategories {
    static let shared = LinkCategories()

    private static let modelKey = "orbit.linkCategory.model"
    private static let chosenKey = "orbit.linkCategory.chosen"

    private var fromModel: [String: String]
    private var chosen: [String: String]
    /// Links already sent to the model this run, so a page redraw never asks twice.
    private var asked: Set<String> = []

    private init() {
        fromModel = UserDefaults.standard.dictionary(forKey: Self.modelKey) as? [String: String] ?? [:]
        chosen = UserDefaults.standard.dictionary(forKey: Self.chosenKey) as? [String: String] ?? [:]
    }

    func category(_ link: CardLink) -> LinkCategory {
        let key = link.url.absoluteString
        if let raw = chosen[key], let category = LinkCategory(rawValue: raw) { return category }
        // A known service name beats the model, which filed Supabase and PostHog under Other.
        if let known = Self.known(link) { return known }
        if let raw = fromModel[key], let category = LinkCategory(rawValue: raw) { return category }
        return Self.guess(link)
    }

    func isChosen(_ link: CardLink) -> Bool { chosen[link.url.absoluteString] != nil }

    /// A hand-picked group; nil goes back to the automatic one.
    func choose(_ category: LinkCategory?, for link: CardLink) {
        chosen[link.url.absoluteString] = category?.rawValue
        UserDefaults.standard.set(chosen, forKey: Self.chosenKey)
    }

    /// Asks the model about links it hasn't sorted yet; the answer lands later and redraws.
    func sort(_ links: [CardLink]) async {
        let new = links.filter { link in
            let key = link.url.absoluteString
            return Self.known(link) == nil && fromModel[key] == nil && chosen[key] == nil && !asked.contains(key)
        }
        guard !new.isEmpty, OnDeviceAI.isAvailable else { return }
        new.forEach { asked.insert($0.url.absoluteString) }
        let input = new.map { (title: $0.title, address: SafeLink.address($0.url)) }
        let answer = await OnDeviceAI.shared.categorize(input)
        for (index, category) in answer {
            fromModel[new[index].url.absoluteString] = category.rawValue
        }
        UserDefaults.standard.set(fromModel, forKey: Self.modelKey)
    }

    /// The group of a link whose host is a service Orbit knows; nil for everything else.
    static func known(_ link: CardLink) -> LinkCategory? {
        let address = link.url.absoluteString.lowercased()
        let rules: [(LinkCategory, [String])] = [
            (.code, ["github.com", "gitlab.com", "bitbucket.org"]),
            (.store, ["appstoreconnect.apple.com", "play.google.com", "revenuecat.com"]),
            (.analytics, ["posthog.com", "sentry.io", "search.google.com/search-console", "mixpanel.com"]),
            (.design, ["claude.ai/artifact", "figma.com"]),
            (.backend, ["supabase.com", "cloudflare.com", "firebase", "vercel.com", "console.aws", "resend.com",
                        "developer.apple.com/account", "icloud.developer.apple.com", "console.cloud.google.com",
                        "console.anthropic.com"]),
        ]
        return rules.first { _, hosts in hosts.contains(where: address.contains) }?.0
    }

    /// A keyword guess from the title and address, shown while the model works (or on a Mac without it).
    static func guess(_ link: CardLink) -> LinkCategory {
        if let known = known(link) { return known }
        let text = (link.title + " " + link.url.absoluteString).lowercased()
        let rules: [(LinkCategory, [String])] = [
            (.docs, ["docs", "/help", "guide", "spec", "notion", "obsidian://", "readme", "plan", "checklist"]),
            (.design, ["design", "mockup", "canvas", "prototype"]),
            (.site, ["privacy", "support", "site", ".app", ".com"]),
        ]
        return rules.first { _, words in words.contains(where: text.contains) }?.0 ?? .other
    }
}
