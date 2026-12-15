# Cost History Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Orbit keeps each service's price history plus optional real bills, and shows spending so far and month by month in the costs popover and on a new Cost history page.

**Architecture:** History lives in the card's service lines (dated parts before the current price) and in `cards/costs/<id>.log`. `OrbitCore` parses, writes and computes month costs; the app target draws one shared glow-line chart in the popover, the page and the app cards.

**Tech Stack:** Swift 6, SwiftUI macOS 26, Swift Charts, XcodeGen, `OrbitCore` package.

**Spec:** `docs/superpowers/specs/2026-12-15-cost-history-design.md` (read it first; this plan does not repeat its rules).

## Global Constraints

- No test target in this project. Each task's check is a `-roundtrip` section (`Orbit/Debug/RoundTrip*.swift`, run with `make roundtrip`, prints `OK …`/`FAIL …`) or an off-screen snapshot (`make shot`). A task is done when its new `OK` lines print and no `FAIL` appears.
- Work in a git worktree: `git -C /Users/serge/code/Workspace/AI-projects/orbit worktree add -b feature/cost-history /Users/serge/code/Workspace/AI-projects/orbit/.claude/worktrees/cost-history-build develop`. The shared checkout holds another session's uncommitted work; never edit it.
- Agents use `-seed` only; never read or write `~/brain/cards/`. Seed bill logs live in `Orbit/Debug/SeedCards/costs/`.
- Only `CardStore` touches card and log files. Every write re-reads the file and replaces only the lines it owns.
- Months are whole months, written `YYYY-MM`. Money is `Decimal`, dollars only; round only for display.
- Copy: "so far", "spent since <Mon YYYY>", "set start", "set price", "Stopped", "+ bill", "bills only", "Cost history", "By app", "last 12 months", "per month, average". Never show "card", "log", "shared id".
- Look: chart style F from the trial (`.claude/worktrees/cost-history/Orbit/Debug/HistoryModernSpike.swift`, `GlowChart`, `ModernLook`, `ModernCard`): violet `0x8B7CF6` → pink `0xF472B6` line, width 3, `.catmullRom`, blurred width-6 copy under it at 0.8 opacity, fill violet 0.32→0, no grid, no y axis, month labels only. Read values from that code.
- Every screen fits `-size 1726x987` without scrolling. No endless animation.
- Version: `MARKETING_VERSION` 0.14.1 → 0.15.0, `CURRENT_PROJECT_VERSION` 29 → 30, CHANGELOG entry, in the last task.
- One plain shell command per Bash call, absolute paths, no scripts, no `sed -i`, never `kill`. Commit with explicit paths.

## Review Focus

- Old-format lines (`- Name · purpose · $8/yr`, `- Name · purpose · ?`, `- Name · purpose`) parse and write back byte-identical. → Task 1 check.
- A purpose containing a word like "from" or a `$` must not be read as history (`- Resend · emails from the site · ?`). → Task 1 check.
- A bill for a service with unknown price or no `from` still counts. → Task 3 check.
- A shared service's past months keep their split when a new app adds it later only if that app's start is after them. → Task 3 check (app B starts 2026-02).
- Changing a price twice in the same month must not add two history parts for that month: the second change replaces the current price only. → Task 4 check.

---

### Task 1: Month and dated service lines

**Files:**
- Create: `OrbitCore/Sources/OrbitCore/Card/Month.swift`
- Modify: `OrbitCore/Sources/OrbitCore/Card/Card.swift:61-74` (`ServiceLine`)
- Modify: `OrbitCore/Sources/OrbitCore/Card/TextLines.swift:207-233` (`service`, `serviceLine`)
- Create: `Orbit/Debug/RoundTrip+History.swift`; Modify: `Orbit/Debug/RoundTrip.swift` (call the new check)

**Interfaces:**
- Produces: `public struct Month: Sendable, Hashable, Comparable { year: Int; month: Int; init?(text: String); var text: String /* "2026-03" */; func adding(_ months: Int) -> Month; static func current(_ date: Date = .now) -> Month; func months(to end: Month) -> [Month] /* inclusive */ }`
- Produces: `public struct PricePeriod: Sendable, Equatable { price: Price; until: Month }`
- Produces on `ServiceLine`: `start: Month?`, `earlier: [PricePeriod]` (oldest first), `stopped: Month?`; init keeps old parameters and adds these with defaults `nil`, `[]`, `nil`.
- Produces: `ServiceLine.price(in month: Month) -> Price?` (nil before `start`, at/after `stopped`, or when `start` is nil).

- [ ] **Step 1:** In `RoundTrip+History.swift` add `static func checkServiceLines() -> Bool` that parses and re-writes each line below and prints `OK`/`FAIL` per line, comparing the written text byte for byte and the parsed fields:
  - `- Supabase · accounts, edge functions · from 2025-10 · $0 to 2026-05 · $25/mo` → start 2025-10, earlier [($0, 2026-05)], price $25/mo
  - `- Expo EAS · builds before native · from 2025-10 · stopped 2026-01 · $19/mo` → stopped 2026-01
  - ``- `apple-developer` Apple Developer Program · team · from 2025-03 · $99/yr`` → sharedID, start 2025-03
  - `- Domain vivipets.app · site and email · $8/yr`, `- Resend · emails from the site · ?`, `- Resend · sign-in emails` → no history, purpose unchanged
  - `price(in:)` for Supabase: 2025-09 nil, 2026-04 `.free`, 2026-05 `.monthly(25)`; Expo 2026-01 nil
- [ ] **Step 2:** `make -C <worktree> roundtrip` → the new lines print `FAIL` (fields missing).
- [ ] **Step 3:** Implement `Month`, `PricePeriod`, the new `ServiceLine` fields and `price(in:)`. Parse: after the name, take parts from the end: last = current price (as today); then, walking back, a part matching exactly `from YYYY-MM`, `stopped YYYY-MM` or `<price> to YYYY-MM` is history; the first part that matches none ends history, and everything before it is the purpose. Write: `name · purpose · from … · <earlier…> · stopped … · price`, omitting empty parts.
- [ ] **Step 4:** `make roundtrip` → all new lines `OK`, existing `OK` lines unchanged.
- [ ] **Step 5:** Commit `OrbitCore/Sources/OrbitCore/Card/Month.swift OrbitCore/Sources/OrbitCore/Card/Card.swift OrbitCore/Sources/OrbitCore/Card/TextLines.swift Orbit/Debug/RoundTrip+History.swift Orbit/Debug/RoundTrip.swift` — "Read and write dated service lines".

### Task 2: Bill log

**Files:**
- Create: `OrbitCore/Sources/OrbitCore/Costs/BillLog.swift`
- Modify: `OrbitCore/Sources/OrbitCore/Store/CardStore.swift` (load bills with the cards like `installs`; write methods)
- Modify: `Orbit/Debug/RoundTrip+History.swift`

**Interfaces:**
- Produces: `public struct Bill: Sendable, Equatable { month: Month; key: String /* service name, or shared id in shared.log */; amount: Decimal }`
- Produces: `BillLog.read(folder: URL, cardID: String) -> [Bill]` (file `costs/<cardID>.log`, tab-separated `YYYY-MM<TAB>key<TAB>amount`; bad lines skipped); `cardID` `"shared"` reads `costs/shared.log`.
- Produces on `CardStore`: `public private(set) var bills: [String: [Bill]]` (keyed by card id, `"shared"` included); `public func logBill(_ cardID: String, _ bill: Bill) throws` (appends one line, creates folder/file); `public func renameBills(_ cardID: String, from old: String, to new: String) throws` (rewrites only lines whose key is `old`).

- [ ] **Step 1:** Add `checkBills(seed:)`: copy the seed to the roundtrip store folder (as `checkStore` does), `logBill("vivi", 2026-07 Supabase 31.40)`, `logBill("vivi", 2026-07 Supabase 2.00)`, reload, expect two bills for Supabase 2026-07; `renameBills("vivi", from: "Supabase", to: "Supabase EU")` → both keys renamed, other lines byte-identical; a line `garbage` in the file is skipped.
- [ ] **Step 2:** `make roundtrip` → `FAIL`.
- [ ] **Step 3:** Implement `Bill`, `BillLog`, the `CardStore` property and methods; the folder watcher already reloads on change, include `costs/` in what it reads.
- [ ] **Step 4:** `make roundtrip` → `OK`.
- [ ] **Step 5:** Commit — "Read and write bill logs".

### Task 3: Month costs

**Files:**
- Create: `OrbitCore/Sources/OrbitCore/Costs/CostHistory.swift`
- Modify: `Orbit/App/AppModel.swift:117-123` (add history accessors next to `cost`)
- Modify: `Orbit/Debug/RoundTrip+History.swift`

**Interfaces:**
- Consumes: `Month`, `ServiceLine.price(in:)`, `Bill`, `CardStore.bills`.
- Produces: `public struct ServiceMonths: Sendable { name: String; sharedID: String?; amounts: [Month: Decimal]; total: Decimal; billsOnly: Bool }`
- Produces: `public struct AppHistory: Sendable { cardID: String; first: Month?; months: [Month: Decimal]; services: [ServiceMonths]; total: Decimal; func sum(_ range: ClosedRange<Month>) -> Decimal }`
- Produces: `CostHistory.app(_ card: Card, shared: Card?, all: [Card], bills: [String: [Bill]], through: Month) -> AppHistory` (own services + the app's shared parts); `CostHistory.all(cards:shared:bills:through:) -> [AppHistory]` (one per card with any spending); `CostHistory.shared(_ shared: Card?, all: [Card], bills: [String: [Bill]], through: Month) -> AppHistory` (cardID `"shared"`, each shared service counted once, for the page's Shared card). The page total = sum of app own services + shared once.
- Produces on `AppModel`: `func history(_ card: Card) -> AppHistory`, `var histories: [AppHistory]`, `var sharedHistory: AppHistory` (through `Month.current()`).

- [ ] **Step 1:** Add `checkHistory()` with in-memory cards (no files) built from these lines, through 2026-04:
  - Card A own: `- Supa · x · from 2026-01 · $0 to 2026-03 · $25/mo`, `- Dom · y · from 2026-02 · $12/yr`, `- Old · z · from 2025-11 · stopped 2026-01 · $10/mo`; `shared: [ad]`. Bills A: `2026-04 Supa 31.40`, `2026-02 Ghost 3`.
  - Card B own: `- K · k · from 2026-02 · $5/mo`; `shared: [ad]`.
  - Shared: ``- `ad` Apple · t · from 2026-03 · $99/yr``.
  - Expect A months: 2025-11 10, 2025-12 10, 2026-01 0, 2026-02 15 (Dom 12 + Ghost 3), 2026-03 74.50 (Supa 25 + Apple 49.50), 2026-04 31.40; A total 140.90; A has a `billsOnly` service "Ghost".
  - Expect B: 2026-02 5, 2026-03 54.50, 2026-04 5; total 64.50. Shared history: 2026-03 99, total 99.
  - Card C own `- Q · q · ?` (no from, unknown) with bill `2026-01 Q 7` → C total 7.
- [ ] **Step 2:** `make roundtrip` → `FAIL`.
- [ ] **Step 3:** Implement per the spec's "What a month costs": a bill replaces the plan amount for its service and month; yearly charge in the month its price started then every 12 months (restart at each change); app active window from earliest own `from` (else the shared service's `from`) until all own services are stopped; shared split equally among apps active that month.
- [ ] **Step 4:** `make roundtrip` → `OK`.
- [ ] **Step 5:** Commit — "Compute month costs".

### Task 4: Edits

**Files:**
- Modify: `OrbitCore/Sources/OrbitCore/Card/CardEdit.swift`, `OrbitCore/Sources/OrbitCore/Card/CardWriter.swift:34-35,226-237`, `OrbitCore/Sources/OrbitCore/Store/CardStore.swift:156-200`
- Modify: `Orbit/Debug/RoundTrip+History.swift`

**Interfaces:**
- Produces `CardEdit` cases: `.changePrice(service: String, Price, from: Month)`, `.setStart(service: String, Month)`, `.stopService(service: String, Month)`; `.addService(ServiceLine)` now writes `from` when set. `.setPrice` stays for old callers.
- `changePrice` rule: if `from` ≤ the current price's own start (its `start` when no `earlier`, else the last `earlier.until`) → replace the price only (a correction; this also makes a second change in the same month replace the first); otherwise append `PricePeriod(old price, until: from)` and set the new price. An unknown old price (`?`) is never kept as history. A service with no `start` gets `start = from`.

- [ ] **Step 1:** Add `checkHistoryEdits(seed:)` on the store copy, each printing the resulting line:
  - `- Supabase · x · from 2025-10 · $0` + changePrice($25/mo, 2026-05) → `- Supabase · x · from 2025-10 · $0 to 2026-05 · $25/mo`
  - same again with ($30/mo, 2026-05) → `- Supabase · x · from 2025-10 · $0 to 2026-05 · $30/mo`
  - changePrice($20/mo, 2025-10) on `- A · a · from 2025-10 · $10/mo` → `- A · a · from 2025-10 · $20/mo`
  - setStart(2026-02) on `- Dom · y · $8/yr` → `- Dom · y · from 2026-02 · $8/yr`
  - stopService(2026-01) on `- Expo · b · from 2025-10 · $19/mo` → `- Expo · b · from 2025-10 · stopped 2026-01 · $19/mo`
  - every other line in the card byte-identical
- [ ] **Step 2:** `make roundtrip` → `FAIL`.
- [ ] **Step 3:** Implement the cases in `CardWriter` and `CardStore.edit` (re-read file, replace only that service line).
- [ ] **Step 4:** `make roundtrip` → `OK`.
- [ ] **Step 5:** Commit — "Edit price history".

### Task 5: Glow chart and costs popover

**Files:**
- Create: `Orbit/Shared/Components/GlowLineChart.swift`, `Orbit/Shared/Components/MonthPicker.swift`
- Modify: `Orbit/Features/Costs/AppCostPopover.swift`, `Orbit/Features/Costs/PriceField.swift`, `Orbit/Shared/Components/CostRow.swift`, `Orbit/Features/AppPage/AppHeader.swift:66-80`

**Interfaces:**
- Consumes: `AppModel.history(_:)`, `CardEdit` cases from Task 4, `CardStore.logBill`.
- Produces: `struct GlowLineChart: View { init(values: [(Month, Decimal)], colors: [Color] = [violet, pink], selected: Binding<Month?>? = nil, showsMonths: Bool = true, glow: Bool = true) }` — used by the popover, the page and the app cards.
- Produces: `struct MonthPicker: View { init(month: Binding<Month>) }` — compact chip "from Dec 2026 ⌃⌄" as drawn in the trial `SpikeEditField`.

- [ ] **Step 1:** Build `GlowLineChart` from the trial `GlowChart` values. Snapshot it in the popover: `make shot ROUTE=app/vivi/costs OUT=/private/tmp/claude-501/orbit-costs.png` after Step 2.
- [ ] **Step 2:** Popover per spec "Costs popover": header total so far + "spent since …"; chart (last 12 months, height 90); rows show "$X so far"; `PriceField` gains a `MonthPicker` and saves `.changePrice`; amber "set start" opens `MonthPicker` and saves `.setStart`; right-click row → "Stopped" saves `.stopService(current month)`; "+ bill" on rows with a log line or on any row via its context menu → amount + month, saves `logBill`; stopped services fold into "N stopped · names · $X so far" (click expands); bills-only services show as rows "<name> · bills only".
- [ ] **Step 3:** `AppHeader` cost caption becomes "<per month> · $X so far" when the app has any history total.
- [ ] **Step 4:** `make shot ROUTE=app/vivi/costs …` and `make shot ROUTE=app/vivi …`, read both images: chart drawn, no clipped text, fits at `EXTRA=-size 1726x987`.
- [ ] **Step 5:** Commit — "Cost history in the costs popover".

### Task 6: Cost history page

**Files:**
- Create: `Orbit/Features/History/HistoryPageView.swift`, `Orbit/Features/History/HistoryAppCard.swift`, `Orbit/Features/History/MonthSplit.swift`
- Modify: `Orbit/App/Router.swift` (`case history`, launch `history`), `Orbit/App/RootView.swift:42-50`, `Orbit/Features/Sidebar/SidebarView.swift:14-20`

**Interfaces:**
- Consumes: `GlowLineChart`, `AppModel.histories`, `AppModel.sharedHistory`.

- [ ] **Step 1:** Route + sidebar row "Cost history" (icon `chart.bar.xaxis`) under Shared.
- [ ] **Step 2:** Page per spec "Cost history page" and the trial `ModernLook`/`ModernCard` values: header figures; main tile with selected month large + change vs previous month (amber when up), range chips (12 months / this year / last year / All, state in `@State`), `GlowLineChart` with `chartXSelection`; side panel "By app" (`MonthSplit`: segmented capsule + list); row of `HistoryAppCard` (Shared included), click → `model.route = .appCosts(id)`, more than 6 cards scroll sideways.
- [ ] **Step 3:** `make shot ROUTE=history OUT=/private/tmp/claude-501/orbit-history.png EXTRA="-size 1726x987"`, read it next to the trial `hist-f` look: same layout, values, colours.
- [ ] **Step 4:** Commit — "Cost history page".

### Task 7: Seed data, version, rules

**Files:**
- Modify: `Orbit/Debug/SeedCards/*.md` (`## Services` lines get `from`, some `to`/`stopped`), `Orbit/Debug/SeedCards/shared.md`
- Create: `Orbit/Debug/SeedCards/costs/vivi.log`, `Orbit/Debug/SeedCards/costs/shared.log`
- Modify: `project.yml:45-46`, `CHANGELOG.md`, `docs/ui-rules.md`, `CLAUDE.md` (routes line: `history`)

- [ ] **Step 1:** Seed: Vivi as in the trial (`SpikeData` in `CostLookSpike.swift`), every other seed app at least one dated service; one stopped service; one `?` without `from` (shows "set start"); Vivi log with Supabase bills 2026-07 31.40, 2026-08 28.10, 2026-11 33.80. Existing cost check (`checkCosts`: Vivi share $1.65, total $8.25) must still print `OK`; update its expected values only if the seed price changes and say so in the commit.
- [ ] **Step 2:** `make roundtrip` → all `OK`; `make shot` for `history`, `app/vivi/costs`, `overview`, `shared` at `-size 1726x987`, read each.
- [ ] **Step 3:** Version 0.15.0 (30), CHANGELOG `## [0.15.0] - 2026-12-15 (build 30)` Added: price history, bills, Cost history page; one `docs/ui-rules.md` line: "Charts use the shared glow line (`GlowLineChart`): no grid, no axis numbers, key figure large above (2026-12-15)."
- [ ] **Step 4:** Commit — "Seed history, 0.15.0".
