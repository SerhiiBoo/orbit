import Foundation

public enum Owner: String, Sendable, Equatable {
    case you, agents
}

public enum CardStatus: String, Sendable, Equatable {
    case active, resting
}

public struct Step: Sendable, Equatable {
    public var title: String
    public var owner: Owner
    public var done: Bool
    public var pinned: Bool
    public var note: String?
    public var link: URL?

    public init(title: String, owner: Owner, done: Bool, pinned: Bool, note: String? = nil, link: URL? = nil) {
        self.title = title
        self.owner = owner
        self.done = done
        self.pinned = pinned
        self.note = note
        self.link = link
    }
}

public struct LogLine: Sendable, Equatable {
    public var date: Date
    public var text: String

    public init(date: Date, text: String) {
        self.date = date
        self.text = text
    }
}

public struct CardLink: Sendable, Equatable {
    public var title: String
    public var url: URL
    public var pinned: Bool

    public init(title: String, url: URL, pinned: Bool) {
        self.title = title
        self.url = url
        self.pinned = pinned
    }

    /// True for the same address, also when only one has the slash browsers add after a bare host.
    public func hasAddress(_ other: URL) -> Bool {
        Self.address(url) == Self.address(other)
    }

    private static func address(_ url: URL) -> String {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return url.absoluteString }
        parts.scheme = parts.scheme?.lowercased()
        parts.host = parts.host?.lowercased()
        if parts.path == "/" { parts.path = "" }
        return parts.string ?? url.absoluteString
    }
}

public struct AccountLine: Sendable, Equatable {
    public var kind: String
    public var value: String

    public init(kind: String, value: String) {
        self.kind = kind
        self.value = value
    }
}

public struct ServiceLine: Sendable, Equatable {
    /// Set only in `shared.md`, where a line starts with the id in backticks.
    public var sharedID: String?
    public var name: String
    public var purpose: String
    public var price: Price
    /// The month the service started; nil when no start is known.
    public var start: Month?
    /// Prices before the current one, oldest first.
    public var earlier: [PricePeriod]
    /// No charge from this month on.
    public var stopped: Month?
    /// False for an old line with no price part (`- Resend · sign-in emails`), so it is written back without `?`.
    public var hasPricePart: Bool
    /// `split by work` on a shared line: each month splits by the apps' commits that month, not equally.
    public var splitByWork: Bool

    public init(
        sharedID: String? = nil, name: String, purpose: String, price: Price,
        start: Month? = nil, earlier: [PricePeriod] = [], stopped: Month? = nil, hasPricePart: Bool = true,
        splitByWork: Bool = false
    ) {
        self.splitByWork = splitByWork
        self.sharedID = sharedID
        self.name = name
        self.purpose = purpose
        self.price = price
        self.start = start
        self.earlier = earlier
        self.stopped = stopped
        self.hasPricePart = hasPricePart
    }

    /// The price charged in `month`: nil with no start, before the start, or from the stop month on.
    public func price(in month: Month) -> Price? {
        guard let start, month >= start else { return nil }
        if let stopped, month >= stopped { return nil }
        return earlier.first { month < $0.until }?.price ?? price
    }
}

public struct CardAction: Sendable, Equatable {
    public var id: String
    public var title: String
    public var run: String

    public init(id: String, title: String, run: String) {
        self.id = id
        self.title = title
        self.run = run
    }
}

public struct Card: Identifiable, Sendable, Equatable {
    public static let maxOpenSteps = 12
    public static let maxPinnedLinks = 6

    public var id: String
    public var name: String
    public var status: CardStatus
    public var accent: String
    public var repo: String?
    public var updated: Date?
    public var state: String
    public var shared: [String]
    public var actions: [CardAction]
    public var devices: [String]
    public var steps: [Step]
    public var log: [LogLine]
    public var links: [CardLink]
    public var accounts: [AccountLine]
    public var services: [ServiceLine]
    public var notes: [String]
    /// Lines of the file Orbit dropped or misread, in file order.
    public var skipped: [SkippedLine] = []

    public init(
        id: String, name: String = "", status: CardStatus = .active, accent: String = "",
        repo: String? = nil, updated: Date? = nil, state: String = "",
        shared: [String] = [], actions: [CardAction] = [], devices: [String] = [], steps: [Step] = [],
        log: [LogLine] = [], links: [CardLink] = [], accounts: [AccountLine] = [],
        services: [ServiceLine] = [], notes: [String] = []
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.accent = accent
        self.repo = repo
        self.updated = updated
        self.state = state
        self.shared = shared
        self.actions = actions
        self.devices = devices
        self.steps = steps
        self.log = log
        self.links = links
        self.accounts = accounts
        self.services = services
        self.notes = notes
    }

    public var openSteps: [Step] { steps.filter { !$0.done } }
    public var doneSteps: [Step] { steps.filter(\.done) }
    public var pinnedLinks: [CardLink] { Array(links.filter(\.pinned).prefix(Card.maxPinnedLinks)) }
}
