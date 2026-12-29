# Cost history

Date: 2026-12-15. Status: draft for approval. Brain note: `~/brain/projects/orbit.md` (2026-12-15 line).
Trial screens (throwaway, git-ignored worktree): `.claude/worktrees/cost-history`, branch `spike/cost-history`,
files `Orbit/Debug/CostLookSpike.swift` (popover look B), `Orbit/Debug/HistoryModernSpike.swift` (page style F),
`Orbit/Debug/HistoryLinesSpike.swift` (page layout D). Run: `-seed -route app/vivi/costs -costLook b`,
`-seed -route history -historyLook f -size 1726x987`.

## Why

Orbit shows only today's price per service. Serhii wants to judge whether each app is worth keeping, so he
needs to see what an app has cost so far and whether that is going up. Expenses only for now.

## Goals

- Every service keeps its price history: when it started, each price change, when it stopped.
- Real amounts for usage-based services (Supabase overage, Resend) where a plan price would be wrong.
- Per app: total spent so far, per year, and month by month. Overall: the same across all apps.
- Adding and changing prices stays as easy as editing a price is today, all from the costs popover.

## Non-goals

- Income, App Store proceeds, profit. Later; an App Store Connect fetch would reopen the 2026-12-11
  "no live billing APIs" ruling.
- Currencies other than dollars.
- Live billing or usage APIs.

## Anti-goals

- Invented history: a service with no start date never counts in totals as if it did.
- A busy page: no grid, no stats bar, no red. Calm rules in `docs/ui-rules.md` hold.
- Losing history when an older Orbit build edits a card.

## Approaches considered

- A. Dated prices on each service line. Little upkeep, but usage-based bills are guesses.
- B. A log of real charges per app. Exact, but every month needs a line; a forgotten month silently lowers totals.
- C. A + B (picked by Serhii): dated prices fill every month; an optional bill log replaces the plan price for
  the months it covers, used only for usage-based services.

## Data

### Service line (cards and `shared.md`)

Today: `- Name · purpose · price`. New: history parts sit between the purpose and the current price, so the
last part is still the current price.

```
- Supabase · accounts, edge functions · from 2025-10 · $0 to 2026-05 · $25/mo
- Domain vivipets.app · site and email · from 2026-02 · $8/yr
- Expo EAS · builds before native · from 2025-10 · stopped 2026-01 · $19/mo
```

- `from YYYY-MM`: the month the service started. Missing = no start known.
- `<price> to YYYY-MM`: an earlier price that applied until (not including) that month. Several allowed, oldest first.
- `stopped YYYY-MM`: no charge from that month on. The last part stays the price it had when it stopped.
- The last part is the current price, as today (`$25/mo`, `$99/yr`, `$0`, `?`).
- Why this order: an older Orbit build reads the history parts as part of the purpose and the last part as the
  price, and its price edit rewrites `name · purpose · price`, so the history text survives. No MAJOR bump needed.
  Such an edit replaces the current price without a `to` part (the old price is lost); accepted, since the
  installed build is replaced by the same release.

### Bill log

`~/brain/cards/costs/<card id>.log`, append-only, tab-separated, one charge per line:

```
2026-07	Supabase	31.40
```

- Own services match by exact name (they have no id). Shared services log to `costs/shared.log` by their
  shared id (`2026-03	apple-developer	99`), which survives a rename.
- A logged month replaces the plan price for that service and month. Two lines for one month add up.
- A bill always counts, even with no `from`, an unknown price, or outside `from`…`stopped`: it is real money.
  A shared bill is split like the plan price.
- A log line whose name matches no service still counts in the app's total and shows as its own row
  "<name> · bills only", so a hand rename never drops money silently. Renaming a service in Orbit rewrites
  that service's log lines in the same edit (the only non-append write).
- Written by Orbit ("+ bill") or by hand/agents. `-seed` gets sample logs under `Orbit/Debug/SeedCards/costs/`.

### What a month costs (computed, never stored)

- Monthly price: its amount in each active month.
- Yearly price: the full amount in the month that price started (`from`, or the month of the change that set
  it), then every 12 months. A price change restarts the cycle. The "per month" figure shown today stays
  amount ÷ 12.
- Free (`$0`): counts as $0 while active.
- Unknown price (`?`) or no `from`: left out of totals; the row shows amber "set price" / "set start".
- Months before `from` and from `stopped` on: nothing.
- The current month counts at its plan price until a bill is logged.
- Shared services: each month's amount is split equally between the apps that list the service in `shared:`
  and are active that month. The overall total counts each shared service once.
- Split by work (2026-12-17): a shared line with a `split by work` part (written before `from`, so older
  builds read it as purpose) splits each month by the active apps' commits that month in their `repo:`
  (local branches, merges left out, author month). A month with no commits among them splits equally.
  The popover's "per month" figure uses the last 12 months' commits: "split by work · 30% here".
- An app is active from its earliest own `from`; with none, from the shared service's `from`. It stays active
  until every own service is stopped (resting apps that still list a shared service keep their share).
- `shared:` has no dates, so removing an id from a card re-splits past months too. Accepted: Orbit never
  removes shared ids on its own, and stopping an app's own services ends its share without touching the past.

## Editing (costs popover)

All writes go through `CardStore` as today; every date defaults to this month.

| Action | UI | Written |
|---|---|---|
| Change a price | edit the amount as today; a small "from" month chip, this month by default | old price becomes `<old> to <this month>`, new price last |
| Correct a price | set "from" to the price's own start month | the price is replaced, no history part added |
| Add a service | "+ Add service": name, purpose, price, from | new line with `from` |
| Stop a service | right-click row → "Stopped" (month picker) | `stopped YYYY-MM` |
| Rename a service | right-click row → "Rename" | the name on its line and on its lines in the bill log, both or neither; shared: the line only |
| Log a bill | "+ bill" on a row → amount, month | line in the bill log |
| Set start | click amber "set start" → month picker | `from YYYY-MM` |

## Screens

### Costs popover (approved look B)

- Header: "<App> costs", total spent so far large, "spent since <first month>" under it.
- Month chart on top, then the service rows as today; each row adds "$X so far" under its price.
  Stopped services fold into one line "N stopped · names · $X so far" that opens them.
- The chart is drawn in the page's F style (smooth glow line, no grid), not bars: two charts of one kind
  never differ (visual-work rule). This replaces the bars shown in trial B.
- App header figure "per month" gains "· $X so far" in its caption.

### Cost history page (approved layout D, style F)

- Sidebar row "Cost history" under Shared; route `history`.
- Header: title, then "spent since …", "last 12 months", "per month, average".
- Main tile: selected month name and amount large on top with change vs the month before; range chips
  12 months / this year / last year / All; one smooth total line, violet→pink gradient with a soft glow and a
  fading fill, no grid, no axis numbers, month labels only. Click or hover a month to select it (rule + dot).
- Side panel in the tile: "By app" segmented capsule for the selected month, then each app and its amount.
- Below: one card per app with spending: total so far, this year's amount, a glow line in the app's colour.
  Each card and "By app" row includes the app's part of the shared services, so it matches that app's costs
  popover; there is no Shared card. Header totals add the apps up plus any shared cost from a month with no
  active app, so each shared service counts once. Click opens that app's page with its costs popover.
- Fits 1726 × 987 without scrolling; with more than 6 apps the cards row scrolls sideways.

## Left to the builder

- File split inside `OrbitCore/Costs` (history parsing, month maths, bill log reader) and the UI.
- How hover selection is done in Swift Charts (`chartXSelection`) and its animation.
- Seed data: give every seed card dated prices and Vivi a bill log, so all states are reachable by route.
- Version: MINOR bump (new card parts older builds keep).
