# Orbit — design

Date: 2026-12-11. Status: approved by Serhii (screens), spec for agents.
Approved screens: `docs/spike/8c.png` (app page), `8d.png` (overview), `8a.png` (sidebar hidden),
`9a.png` / `9b.png` (costs), `7b.png` (action running), `5b.png` / `5c.png` / `5d.png` (editing states),
`palette.png` (⌘K). Spike source that drew them: `docs/spike/Sources/Spike/` (SwiftUI, throwaway, values
readable there). `docs/spike/` is git-ignored.

## Why

Serhii runs many side apps at once (Vivi, Postboard, Attiko, Invoice Tracker, Mandry, Wimmo…). Each has
services, accounts, costs, links and a roadmap scattered over brain notes, repo checklists and artifacts.
Coming back to an app means digging. Orbit is one calm Mac window that shows, per app: where it stands,
what is next and whose it is, links, devices and builds, and what it costs. Work still happens in Claude
Desktop sessions; Orbit is the place his attention goes between them.

AI Manager (`~/code/Workspace/AI-projects/ai-manager`) tried to be a hub that drives agents and failed:
"too heavy to use", approvals and updates never fit. Orbit must not repeat that.

## Goals

- Recover an app's state in seconds: one sentence, the next step (you / agents), the path to release.
- Find any link (console, repo, artifact, site) in one click or ⌘K.
- See and edit what each service costs, per app and in total, with shared services counted once.
- See what build is on which device, and start the project's own deploy commands.
- Light editing on the page; the data stays plain markdown in the brain vault, readable in Obsidian.

## Non-goals

- No agent runs, queues, approvals, chats or learning (all of AI Manager's machinery).
- No live billing or usage APIs; prices are typed by Serhii or agents.
- No iPhone app, no server, no sync of its own (the vault already syncs through iCloud Drive).
- No passwords, keys or tokens anywhere in the data. Account names and links only.

## Anti-goals (it fails even if it works)

- Information overload: counts, red badges, "blocking" tags, stats bars, long lists. Serhii rejected that
  round outright ("It should concentrate on main things, don't get as information overhead").
- Agents flooding the cards until he stops looking. Every list has a hard cap (below).
- Orbit owning the data so that Obsidian or agents can't read it.
- Taking focus: Orbit never activates itself; its debug snapshots draw off screen.

## Approaches considered

- **A. Native SwiftUI Mac app over markdown cards in the vault** — picked. Native glass, ⌘K, local git
  reads, runs commands, Obsidian sees the same files.
- B. A Claude Artifact installed as a Mac app with its database — fast, opens on the phone, but data
  lives on claude.ai, no local git or commands, HTML can't show Liquid Glass (Postboard lesson).
- C. An Obsidian Bases/Dataview page — zero app, but the UI ceiling fails the "really cool UX" ask.

## Data

All data lives in the vault (`~/brain` → iCloud Obsidian vault), folder `~/brain/cards/`:

- `cards/<id>.md` — one card per app (`vivi.md`, `postboard.md`, `attiko.md`, `invoice-tracker.md`,
  `mandry.md`, `wimmo.md`).
- `cards/shared.md` — services and accounts used by several apps.
- `cards/installs/<id>.log` — install lines written by deploy tools (below).

Orbit discovers cards by listing the folder; a new file is a new app. Brain project notes
(`~/brain/projects/<id>.md`) stay the long history; the card links to its note and never copies it.

### Card format

Frontmatter (YAML):

```yaml
name: Vivi
status: active            # active | resting
accent: "#FF7A59"
repo: ~/code/Workspace/AI-projects/Vivi
note: projects/vivi.md    # vault-relative
updated: 2026-12-11       # set by whoever last changed the card
state: 1.0 waits on App Store business setup and the Plus products.   # one sentence, <= 120 chars
shared: [apple-developer, cloudflare]   # ids from cards/shared.md this app uses
actions:
  - id: testflight
    title: Send to TestFlight
    run: pets testflight
  - id: phones
    title: Debug to phones
    run: pets deploy
devices: [iPhone Air, iPhone Max, TestFlight]   # rows shown in Devices, in this order
```

Body sections, in this order (Orbit reads by heading; unknown sections are kept untouched):

```markdown
## Roadmap
- [ ] Finish App Store Connect Business setup @you
  Paid Apps Agreement, bank account, tax forms. Apple checks for days, so it goes first.
  https://appstoreconnect.apple.com/business
- [ ] Create the 3 Plus products @you 📌
- [ ] Personal-data reductions (server migration + app build) @agents
- [x] App Store Connect listing filled @agents
- [x] Server retention sweep live @agents

## Log
- 2026-12-11 0.102.1 shipped: Add to the walk is a coral button
- 2026-12-10 Server retention sweep ran for the first time

## Links
- [App Store Connect](https://appstoreconnect.apple.com) #pin
- [Business](https://appstoreconnect.apple.com/business) #pin
- [Pet Page Design System](https://claude.ai/artifact/8heJHFzJFrk7E7xK2SRK6K)

## Accounts
- Apple team: 7SVX3S6K79
- Domain: vivipets.app
- Email: no-reply@vivipets.app

## Services
- Supabase · accounts, Territory, edge functions · $25/mo
- Resend · sign-in codes · ?
- iCloud / CloudKit · included · $0

## Notes
- Ask Albina for a fresh Luna photo before the screenshot round.
```

Rules of the format:

- **Roadmap:** open steps in order; the first open step is **Now**, the next two are **Next**, the rest
  **Later**. Done steps (`- [x]`) are listed after the open ones, newest done first, shown collapsed
  ("2 done"). `@you` / `@agents` is the owner. `📌` = Serhii moved this step; agents never move a pinned
  step, they place new steps around it. Indented lines under a step: first non-URL lines = the step note,
  a URL line = the step link (shown as the step's button, e.g. "Open Business"), indented `- [ ]` / `- [x]`
  lines = sub-steps (a tickable checklist), `[text](url)` = an inline link. An open `@you` step always
  has its how-to: a why line, then sub-steps Serhii can follow without asking. **Cap: 12 open steps.**
- **Log:** newest first, one line each, dated. Feeds "Since you looked". **Cap: 20 lines** (writers drop
  the oldest).
- **Links:** `#pin` marks the ones shown on the page and the overview tile. **Cap: 6 pinned**; the rest
  show in "More links". Icon and short label come from the host/title (spike `Monogram.style`).
- **Accounts:** `Kind: value`, names only.
- **Services:** `Name · what it is for · price`. Price is `$N/mo`, `$N/yr` (shown as per month), `$0`, or
  `?` (shown as "set price").
- **Notes:** Serhii's only. Agents never write here.

### shared.md

Same frontmatter style with `name: Shared`, plus `## Services` where each line starts with an id in
backticks: ``- `apple-developer` Apple Developer Program · team 7SVX3S6K79 · $99/yr``. `## Links` and
`## Accounts` as in a card. An app's share of a shared service = price ÷ number of cards that list it in
`shared:`. App cost = own services + shares. Overall total = all own services + each shared service once.

### Install log

`cards/installs/<id>.log`, append-only, tab-separated:
`2026-12-01T10:02  iPhone Air  0.94.1  212  testflight`. Orbit shows, per device in the card's
`devices:` list, the newest line for that device. Lines are written by the project's own deploy tools
(`pets testflight`, `pets deploy`, `make ship`), not by Orbit, so installs done from a terminal count too.
Adding that one line to each tool is a separate change per project (see Rollout).

### What Orbit computes (never stored)

- **On develop:** `MARKETING_VERSION` + `CURRENT_PROJECT_VERSION` from `<repo>/project.yml` if present.
- **Last commit:** `git -C <repo> log -1 --format=%ct` (read-only git, never on the main thread).
- **Outdated:** repo's last commit is 2+ days newer than `updated` → grey "outdated" word.
- **Updated:** the card file changed since Serhii last opened that app in Orbit (last-opened times kept in
  Orbit's own UserDefaults) → accent dot in the sidebar, accent outline on the overview tile.
- **Since you looked:** Log lines dated after the last-opened time, max 3.
- **Ring:** done / (done + open) roadmap steps.

## Screens

Dark first (the approved look); light mode follows the system with the same layout. Window min size
1200×780. Values (sizes, spacing, colours, radii) are read from the spike source.

### Window and sidebar (8c, 8d, 8a)

- Native `NavigationSplitView` sidebar (system glass): **Overview**, **Shared**, then **Active** apps,
  then **Resting** apps (dimmed), each list in the app order below. Each app row: small progress ring, name
  (a small pin when kept on top), its Now step in one line with a you/agents glyph, an accent dot on the right
  when updated; the selected row glows softly in its accent. Bottom: total "$X / month" (hover → 9b).
- Sidebar can be hidden (system toggle); then the top bar shows a "‹ Projects" back button (8a).
- Top bar right: search button "⌘K".

### Overview (10c "Focus + rings", was 8d)

The first app in the order gets the app page header block: big ring with "x/y steps", name +
"updated"/"outdated" word, state sentence, pinned link icons and monthly cost, the real path line and the
Now card; the page glows in its accent. The rest are compact ring cards in three columns: ring, name +
"updated"/"outdated", state, Now step with its owner glyph, link icons, cost. Resting cards dimmed. No
counts, no red.

**Order** (Serhii, 2026-12-11), used by the Overview and both sidebar lists:
1. Pinned apps first, in the order they were pinned; nothing reorders them.
2. Then unpinned apps, active before resting, each by latest activity, newest first: the newest of the
   repo's last commit, the card file's change date (and its `updated:` date) and the last time Serhii opened
   the app in Orbit. Opening an app bumps it.
3. The first app in the order is the focus block, pinned or not; a pinned resting app stays where its pin puts it.

**Keep on top:** right-click a sidebar row, a ring card or the focus block → "Keep on top" / "Stop keeping on
top". Pins are a view preference in Orbit's UserDefaults (`orbit.pins`, card ids in pin order), never
written to cards; a pin whose card is gone is ignored.

### App page (8c)

Header: progress ring (done/total), name, state sentence; three figures (on develop, on phones, per
month — hover/click per month → 9a); "Since you looked" (max 3 lines). Then the path line across the full
width (done stops filled, current glowing, future dotted, labels alternate above/below). Then three
columns: **Now** (big card: owner, title, note, tick circle, link button), **Next** (2 slim cards) and
**Later** (list, "N of 8", "+ Add step"), **Devices** (rows from the install log + the card's actions as
buttons), **Links** (6 icons, "+ add · N more"), **Notes** (one line, "+N").

### Shared page

Same page shell, no roadmap: shared services with prices and which apps use each, links, accounts.

### Editing (5b, 5c, 5d, 9a)

Every edit is written to the card file immediately:

- Tick a step (circle on the card, dot on the path) → `- [x]`, moved to the done group.
- "+ Add step" → inline field with you/agents switch; at 12 open it asks which step to drop or merge.
- Drag steps between Now / Next / Later → reorders lines; the moved step gets `📌`.
- Click a step → popover (5c): owner switch, note, link, Mark done, Move to Now, delete.
- "+ add" link → popover (5d): paste URL, title and icon filled, "Pin on the card" switch; a 7th pin
  names the pinned link that moves to More.
- Prices: hover "per month" → popover (9a), click a price to type it with a per month / per year picker;
  "+ Add service". Shared prices are edited on the Shared page.
- Notes: click to edit in place.
- "Open in Obsidian" opens the card (`obsidian://open?path=…`).

Writes re-read the file right before changing it and replace only the lines they own, so an agent's or
Obsidian's edit made a second earlier is kept. Orbit watches `cards/` and reloads on any change.

### Actions (7b)

A card's `actions` show as buttons in Devices. Running one: `/bin/zsh -ic "<run>"` with the repo as the
working directory, output streamed; the button area shows a progress line with the latest output line and
Stop (terminates only that process). On finish: success or the last error lines, and the full output in
a sheet on click. The first run of an action, and any run after its `run` text changed, shows the exact
command and working directory for Serhii's OK; approved command texts are remembered per card in Orbit's
UserDefaults. This stops a command planted in a card from running on one click.

### ⌘K (palette.png)

One field over all cards: apps, links, services, steps. Enter opens the link (or the app), ⌘Enter opens
the app page, ⌘C copies a link.

## Keeping cards current (the agent side)

A global rule line for every session in Serhii's projects (Orbit's own change adds it to
`~/.claude/rules/agents-and-sessions.md`): at the end of work on an app, update its card — `state`
sentence, tick done steps, add new steps within the cap, one Log line, links/services if they changed,
`updated` date. Never write Notes; never move a `📌` step. The "outdated" word is the visible check.

## Stack and project

- SwiftUI macOS 26, Swift 6. `project.yml` (XcodeGen) with the app target `Orbit` and a local package
  `OrbitCore` (card parsing and writing, cost maths, install log, git/project.yml reads, command runner).
  App target is UI only. Patterns: `xcodegen-makefile-build`, `app-versioning-changelog`,
  `debug-launch-args`, `fenced-project-cli` (Postboard's Makefile is the closest example).
- Bundle id `app.orbit.mac`, team `7SVX3S6K79`, no App Sandbox (reads the vault and repos, runs
  commands), hardened runtime on. Installed to `/Applications/Orbit.app` from `main` via `make ship`.
- No SwiftData: the files are the store. Parsed cards are value types; one `CardStore` owns reading,
  watching and writing.
- Glass only on floating controls (sidebar, toolbar, buttons); content stays on plain cards.
- Debug: `-seed` reads bundled sample cards (the spike's data) instead of the vault, so agents never touch
  Serhii's cards; `-route overview|shared|app/<id>|app/<id>/costs|palette`; `-snapshot <png>` renders the
  window off screen without activating the app (set `.prohibited`, pump the run loop; never `NSApp.run`
  for snapshot runs, never `activate`).
- No tests (Serhii's apps); verify by building and running.
- Remote: private `github.com/SerhiiBoo/orbit`. Branches: `develop` for work, `main` installed.

## Rollout

1. Build Orbit against `-seed` data until the approved screens match (parity pass, spike left / app right).
2. Write the six real cards and `shared.md` from brain notes and repos (agent task; prices stay `?`
   unless a file states them).
3. Add the global card-update rule line.
4. Per project, one line in its deploy tool to append to the install log (Vivi `pets`, Postboard
   `make ship`, Attiko's Makefile). `pets` lives in `~/.bash_vibe`, which needs Serhii's approval.

## Settled after the builder check (agent calls, 2026-12-11)

- **Running `pets`:** `pets` is a shell function from `~/.bash_vibe`, sourced only by `~/.zshrc`. Actions
  run `/bin/zsh -ic "<run>"` (interactive, so `.zshrc` loads) with stdin closed. A tool that asks a
  question fails and shows its output; Orbit never answers prompts.
- **`updated:` belongs to agents.** Orbit's own edits never change it, so "outdated" keeps meaning "the
  agent didn't refresh the card". The "updated" dot means "changed by someone else since Serhii last
  opened the app": after each of its own writes Orbit stores the file's content hash; a load whose hash
  differs from both that and the hash seen at last open lights the dot.
- **Files past the caps:** Orbit shows the capped view (first 12 open steps with "+N more" under Later,
  first 6 `#pin` links, newest 3 log lines) and never trims lines it didn't write. Unknown price text
  shows "set price". Writers (agents) are told the caps by the rule line.
- **13th open step:** the sheet lists the open steps; Serhii picks **Drop** (the step is deleted) or
  **Merge into** (the new title is added as a note line under the chosen step). Then the new step is added.
- **Sidebar:** the spec wins over 8c/8d: Overview, Shared, Active, Resting (Shared appears in 9a/9b).
- **iCloud:** resolve `~/brain` to its real path before watching; a card that is not downloaded yet is
  shown as loading and read once the file arrives.
- **Rollout in this plan:** steps 1–3 are tasks of Orbit's plan (step 2 writes the real cards in the vault;
  step 3 edits the global rule file). Step 4 is one small commit per project repo at the end (Postboard,
  Attiko Makefiles); `pets` in `~/.bash_vibe` goes on Serhii's approval list with the exact line.
- Log lines dated the same day as the last open count as new.

## Left to the builder

- Markdown parsing approach (a small line-based parser is enough; no dependency without asking).
- File watching mechanism (DispatchSource / FSEvents).
- Path line geometry and animation, popover vs sheet details, keyboard shortcuts beyond ⌘K.
- How "Debug to phones" hides on apps without that action (it is just absent from `actions`).
