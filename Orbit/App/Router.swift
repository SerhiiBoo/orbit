import Foundation

enum Route: Hashable {
    case overview
    case shared
    case history
    /// Every app's keys.
    case keys
    case app(String)
    /// Opens the app page with its costs popover, then becomes `app`.
    case appCosts(String)
    case palette

    /// Parses a `-route` value. `totals` and the editing states open the Vivi page; `Panel(launch:)` opens the panel.
    init?(launch: String) {
        let parts = launch.split(separator: "/").map(String.init)
        switch parts.first {
        case "overview": self = .overview
        case "shared": self = .shared
        case "history": self = .history
        case "keys": self = .keys
        case "palette": self = .palette
        case "totals": self = .app("vivi")
        case "app" where parts.count >= 2:
            self = parts.count >= 3 && parts[2] == "costs" ? .appCosts(parts[1]) : .app(parts[1])
        default: return nil
        }
    }

    /// The app this route shows, if any.
    var cardID: String? {
        switch self {
        case .app(let id), .appCosts(let id): id
        case .overview, .shared, .history, .keys, .palette: nil
        }
    }
}

/// The one popover or sheet open on the page. Kept in the model so debug routes can open them.
enum Panel: Equatable {
    case appCosts
    case totals
    case addStep
    case step(String)
    /// A step opened from its dot on the path line (a separate popover anchor from its row).
    case pathStep(String)
    case addLink
    /// Every link of the card, to open or reorder.
    case moreLinks
    case cap(String)
    case notes
    /// Lines of the page's file Orbit couldn't read.
    case skipped
    /// The approval sheet for an action id of the current card.
    case approve(String)
    /// The full output of the current card's last run.
    case output
    /// The card's images: grid by category, or one image large when `preview` names its file.
    case media(preview: String?)
    /// The app's keys from its `secrets.yml`.
    case keys
    /// The Cost history share image: preview, wide or portrait, copy and share.
    case shareCosts

    #if DEBUG
    /// The panel a `-route` opens; `step` opens the first Next step of the card.
    init?(launch: String, openSteps: [String]) {
        let parts = launch.split(separator: "/").map(String.init)
        if parts.first == "totals" {
            self = .totals
            return
        }
        if launch == "shared/skipped" {
            self = .skipped
            return
        }
        guard parts.first == "app", parts.count >= 3 else { return nil }
        switch parts[2] {
        case "costs": self = .appCosts
        case "add-step": self = .addStep
        case "add-link": self = .addLink
        case "more-links": self = .moreLinks
        case "notes": self = .notes
        case "skipped": self = .skipped
        case "step" where openSteps.count > 1: self = .step(openSteps[1])
        case "cap": self = .cap(LaunchOptions.current.draft ?? "")
        // `-route app/<id>/path-step -draft "<step title>"`: that step opened from its path dot.
        case "path-step": self = .pathStep(LaunchOptions.current.draft ?? "")
        case "approve" where parts.count >= 4: self = .approve(parts[3])
        case "output": self = .output
        // `-route app/<id>/media -draft <file name>` opens that image large.
        case "media": self = .media(preview: LaunchOptions.current.draft)
        case "keys": self = .keys
        default: return nil
        }
    }
    #endif
}
