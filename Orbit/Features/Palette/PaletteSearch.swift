import OrbitCore
import SwiftUI

/// One row of the ⌘K results.
struct PaletteHit: Identifiable, Equatable {
    enum Kind: String, CaseIterable {
        case apps = "Apps"
        case links = "Links"
        case services = "Services"
        case steps = "Steps"

        /// Rows shown per group; the count above still says how many matched.
        var cap: Int { self == .links ? 6 : 3 }
    }

    let kind: Kind
    let title: String
    let sub: String
    let cardID: String
    let appName: String
    let accent: String
    /// Enter opens this; nil opens the app page.
    let url: URL?
    /// Picks the tile colour and symbol (`Monogram`).
    let iconKey: String

    var id: String { "\(kind.rawValue)|\(cardID)|\(title)|\(url?.absoluteString ?? "")" }
}

@MainActor
enum PaletteSearch {
    /// Matches app names, link titles and hosts, services and open step titles, grouped and capped.
    /// An empty query lists the apps.
    static func results(query: String, cards: [Card]) -> [PaletteHit] {
        let all = matches(query: query, cards: cards)
        return PaletteHit.Kind.allCases.flatMap { kind in
            all.filter { $0.kind == kind }.prefix(kind.cap)
        }
    }

    /// Every match, uncapped, for the "N results" count.
    static func matches(query: String, cards: [Card]) -> [PaletteHit] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        func hit(_ texts: String...) -> Bool {
            needle.isEmpty || texts.contains { $0.lowercased().contains(needle) }
        }
        var apps: [PaletteHit] = []
        var links: [PaletteHit] = []
        var services: [PaletteHit] = []
        var steps: [PaletteHit] = []
        for card in cards {
            if hit(card.name) {
                apps.append(row(.apps, card.name, card.state, card, url: nil, icon: card.name))
            }
            guard !needle.isEmpty else { continue }
            for link in card.links where hit(link.title, link.url.host() ?? "") {
                links.append(row(.links, link.title, link.url.absoluteString, card, url: link.url, icon: Monogram.key(link)))
            }
            for service in card.services where hit(service.name, service.purpose) {
                services.append(row(.services, service.name, service.purpose, card, url: nil, icon: service.name))
            }
            for step in card.openSteps where hit(step.title) {
                steps.append(row(.steps, step.title, step.note ?? (step.owner == .you ? "you" : "agents"), card, url: nil, icon: "note"))
            }
        }
        return apps + links + services + steps
    }

    private static func row(_ kind: PaletteHit.Kind, _ title: String, _ sub: String, _ card: Card, url: URL?, icon: String) -> PaletteHit {
        PaletteHit(
            kind: kind, title: title, sub: sub, cardID: card.id, appName: card.name,
            accent: card.accent, url: url, iconKey: icon
        )
    }
}
