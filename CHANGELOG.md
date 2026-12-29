# Changelog

All notable changes to this app. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow semver, with the build number in brackets.

## [0.25.0] - 2026-12-29 (build 52)

### Added
- Pin or unpin a saved link: right-click it on an app's page or in the list of all links. With six pinned, the menu names the link that loses its pin ("Pin instead of Cloudflare dashboard").
- Rename a service: right-click it in an app's costs or on the Shared page. Its bills move to the new name with it, and if one of the two files can't be written, neither changes. A name that is taken, or that would mix two services' bills, says so under the field.
- Debug: `-route app/<id>/costs/rename` and `shared/rename` (`-draft <name>`).

### Fixed
- A pinned link added to an app with more than six pins now shows among the six. The message names every link it replaces, and the swap is one write.
- Adding an address an app already has no longer makes a second link: Add link says which link it is.

### Removed
- The `note:` field of a card, which nothing showed. The line stays in the file.

## [0.24.1] - 2026-12-29 (build 51)

### Changed
- App page: "Since you looked" sits under the Now card instead of in the header, and the Now card is as tall as its step needs. In a narrow window the header's four figures go two by two.

### Fixed
- The app name in the header was cut to "P…" in windows around 1440 wide and narrower.
- At the smallest window width the app page was wider than the window, so the sidebar and the right column were cut off. The columns now shrink with the window.
- The tick shown for a moment while a step is marked done was black on black in light mode.

## [0.24.0] - 2026-12-28 (build 50)

### Added
- Renewals coming up: a grey line with a calendar icon ("X renews next month · $99") when a yearly service is about to charge again, from the month before through the renewal month. Under the app's header, and above "Needs you" in the menu bar.
- Key expiry dates: a key in `secrets.yml` can have an `expires:` date. Its row shows a ring that empties over the last 30 days; Keys, the app header, Overview and the menu bar say "1 expiring" in amber or "1 expired" in red.
- Lines not read: a quiet "1 line not read" next to Open in Obsidian, and on the Shared page, when a line in an app's file couldn't be read. A click shows the line and why.
- Debug: `-route app/<id>/skipped` and `shared/skipped`; `-now` also sets the clock for renewals and key dates.

### Fixed
- Sheet buttons such as Done were black on black in light mode.

## [0.23.2] - 2026-12-28 (build 49)

### Fixed
- Costs no longer open by themselves: an app's costs and the sidebar total open on a click only, not when the pointer is over them. Opening an app from Cost history still shows its costs, once.

## [0.23.1] - 2026-12-28 (build 48)

### Removed
- Code nothing used: the owner tag from the first Overview, a price edit replaced by price history, a second money format and a few unused values. Nothing changes on screen.

## [0.23.0] - 2026-12-17 (build 47)

### Changed
- The Cost history share button opens a popover instead of a menu: the image as it will be sent, a Wide / Portrait switch, Copy (one clipboard item, PNG and TIFF) and Share…. The image is drawn again if the costs change while it is open.
- The wide image is exactly 1200 × 675 (was 1200 × 676).

### Fixed
- Off-screen snapshots start pages settled instead of catching them mid fade-in, and Cost history snapshots read the repos first so split-by-work costs match the app.

## [0.22.0] - 2026-12-17 (build 46)

### Added
- Cost history share button (next to the range switch): shares the breakdown as a wide (1200 × 675) or portrait (960 × 1200) PNG. The image follows the page: app chip, range, Month or Total, and the selected month. Always dark, with a small Orbit mark; long lists show the top five and "N more".
- Debug: `-shareImage` with `-route history/<id>[/total] -snapshot <png>` writes the share image through the same renderer (`-shareLook wide|card|all`).

## [0.21.0] - 2026-12-17 (build 45)

### Added
- Cost history split has a Month / Total switch: Total adds up each app (or each service of the picked app) over the chart's range, so "All" shows what each cost since the start.

### Changed
- Cost history picks the app from a row of chips under the title instead of a menu.

### Fixed
- The split bar no longer runs past its width when many small parts get the minimum size.

## [0.20.0] - 2026-12-17 (build 44)

### Added
- Cost history can show one app: an "All apps" chip next to the title picks the app. The header figures, the main line (in the app's colour) and the month split follow it; the split lists that app's services instead of apps.
- Debug route `-route history/<id>` opens the page narrowed to that app.

## [0.19.0] - 2026-12-17 (build 43)

### Added
- Shared services can split by work: a `split by work` part on the line in `shared.md` splits each month by the apps' commits that month, instead of equally. A month with no commits splits equally.
- The costs popover says how it split ("split by work · 42% here", from the last 12 months' commits); the Shared page says "split by work" instead of "$X each".
- Repo reads count commits per month (one `git shortlog` per repo).

## [0.18.5] - 2026-12-16 (build 42)

### Changed
- Keys: the top is now a band with a big ring, what needs you ("3 keys need you · 4 in place · 1 ready to push · 3 to add"), and a pill per destination (Supabase secrets, Vault, each repo file) with its own small ring and count.
- Keys cards: a header tinted in the site's colour with the key count, a status pill ("+ 1 to add", "↑ ready to push", "✓ all pushed") and Open; thin lines between keys.
- Each key lists its destinations by name as small chips under it (green with ✓ once pushed), instead of bare icons.

## [0.18.4] - 2026-12-15 (build 41)

### Fixed
- Keys: the ring's left edge was cut flat; the sheet's scroll area clipped the half of the stroke that sits outside the ring's frame.

## [0.18.3] - 2026-12-15 (build 40)

### Fixed
- Keys kept showing keys as "ready to push" after they were pushed: the page showed the last check, made by an older build that misread Vault. Opening Keys now checks again when that check is older than 10 minutes, had an error, or doesn't cover every key.
- The how-to under a missing key (or one being replaced) is back on the website cards.

## [0.18.2] - 2026-12-15 (build 39)

### Changed
- Keys look (picked 4f): a ring with "N of M keys in place", then one glowing card per place you get keys (Apple Developer, Resend, Supabase, Made by Orbit, Fixed in secrets.yml) with an Open link. Each key shows an icon per destination tinted by what it holds; missing keys show their paste field or file drop on the card. Push is a quiet button on the keys that need it, and Replace / Make New Value moved into a ⋯ menu. The sheet is taller.

## [0.18.1] - 2026-12-15 (build 38)

### Fixed
- Keys: Vault entries stayed "set" after a good push. The supabase CLI answers a plain list outside agent mode, and Orbit only read the `{"rows": …}` form, so it never saw the hash it had written.

## [0.18.0] - 2026-12-15 (build 37)

### Added
- Media multi-select: ⇧-click picks a range, ⌘-click one more, or the round tick on a tile under the pointer. While images are picked a click picks or unpicks; with none picked a click still opens the image large.
- A bar over the grid acts on all picked images: Copy (⌘C, one clipboard item per image), Share, Delete (⌫, Undo puts all back), Select All (⌘A) and clear (Esc). Right-click a picked image for the same.

## [0.17.0] - 2026-12-15 (build 36)

### Added
- Keys: each app lists the keys it needs in `secrets.yml` at its repo root (name, where it goes, where to get it; manual, generated or fixed). Values live only in the macOS Keychain (`orbit.<app>.<NAME>`, or `orbit.shared.<group>.<NAME>` for keys several apps share).
- App header: "N missing" keys figure, red while a key has no value; it opens the Keys sheet. Each key shows its status (missing, set, pushed, out of date), where it goes, a Get it link, a paste field or a file drop (.p8), and Push, Rotate or Replace.
- Push sends values to Supabase Edge Function secrets (a 0600 temp file, deleted at once), Vault (SQL on stdin, value base64 encoded) and git-ignored `.env` / `.xcconfig` files in the repo (atomic replace, other lines kept). Values never go in arguments, logs or the screen; failures show the reason without the value.
- Check asks each target what it holds by SHA-256: Supabase's secret digests, the hash Orbit writes into each Vault entry's description, and the repo files.
- The first push, and any push after `secrets.yml` sends a key somewhere new, asks to approve every key and target.
- Keys page in the sidebar with every app's keys; missing keys show on the Overview card, the sidebar row and the menu bar panel.
- `<cards>/<app>.keys-status.json` with name → missing, set or pushed, for agents.

## [0.16.0] - 2026-12-15 (build 35)

### Added
- Shared: "Add service" under the services, with name, price, purpose, start month and the apps that use it. Orbit writes the line to shared.md and the service's id into each picked app's `shared:` list.
- Shared: right-click a service › Used by, to add or remove apps later.

## [0.15.4] - 2026-12-15 (build 34)

### Fixed
- Copying a media image pasted it twice in apps that take both files and pictures. Copy now puts one clipboard item that holds the file and the picture.

## [0.15.3] - 2026-12-15 (build 33)

### Changed
- Back from a large image, the media grid scrolls to that image and rims it, instead of starting at the top.

## [0.15.2] - 2026-12-15 (build 32)

### Fixed
- Deleting a media image failed with "you don't have permission to access it": the vault is in iCloud Drive, whose Trash Orbit may not touch directly. Images now go to the Trash the way Finder sends them, and Undo restores a copy Orbit keeps.

## [0.15.1] - 2026-12-15 (build 31)

### Changed
- Media opens in its own window, one per app, instead of a sheet over the page. The main window stays usable while it is open, and Orbit can quit (an open sheet refused it).

## [0.15.0] - 2026-12-15 (build 30)

### Added
- Price history: a service line keeps its earlier prices and start month (`from 2025-10 · $0 to 2026-05 · $25/mo`), and a stopped service keeps its stop month. Older lines read and write back unchanged.
- Bills: "+ bill" logs what a month really cost, in `costs/<app>.log` (`costs/shared.log` for shared services). A bill replaces the planned price for its month.
- Costs popover shows spending so far and month by month on a glow line, with "set start" for a service that has no start month.
- Cost history page (sidebar, under Shared): totals since the first cost, the last 12 months and the monthly average; a month-by-month line with the selected month split by app; one card per app. Each app's figures include its part of the shared services and match its costs popover.
- Shared services take a start month ("set start"), bills ("+ bill", by shared id) and a stop month (right-click "Stopped") on the Shared page; the costs popover's shared rows take a start month and bills too.
- Add service in the costs popover takes a price.

### Fixed
- The monthly average (Cost history header, costs popover) divided by 12 for apps younger than a year; it now divides by the months they ran.
- "So far" and the chart now update right after an edit or a bill, and again when the month turns.
- Bills save off the main thread, and a failed bill shows a plain message.
- "+ bill" shows when a row is hovered, and on stopped services too.
- The month chip reads "started" when a service has no start month yet; the chart caption says "billed" once this month has a bill.
- Shared costs from months with no active app no longer leave empty months behind on the Cost history page.

## [0.14.1] - 2026-12-15 (build 29)

### Fixed
- A quick scroll on an app page stuttered when the Mac was busy: every card and row sliding under the pointer started its hover animation (shadows, scale, highlight). Hover effects now wait until the page stops scrolling.
- Media large view: → and ← moved only one image, then kept reopening it; ⌫ after moving could trash the image first opened. The keys now act on the image open when pressed.

## [0.14.0] - 2026-12-15 (build 28)

### Added
- Media: Delete moves an image to the Trash, from the large view (button or ⌫) or the Trash button on a grid tile under the pointer. Undo (⌘Z) puts it back; the large view moves on to the next image.
- Media large view shows "9 of 35".

### Fixed
- ← and → in the Media large view did nothing: they waited for keyboard focus the view never had. They now work as shortcuts of the side buttons, which are round and easier to see.

## [0.13.0] - 2026-12-15 (build 27)

### Added
- Media on each app page: a line of small previews that opens a sheet with every image of the app, by category, with pixel and file size. Images live in `~/brain/media/<app>/<category>/`; any folder name is a category.
- Click an image to see it large; ← and → step through, and Copy, Show in Finder and Share send it on. Images drag straight out into other apps.
- Add images with the Add menu (several at once, or whole folders), by dropping files or folders on the sheet, on a category, or on the app page's Media line. Agents add them by copying files into the folder.

### Changed
- Link group chips and media category chips share one chip component.

## [0.12.2] - 2026-12-14 (build 26)

### Changed
- A card holds up to 12 open roadmap steps (was 8); the 13th asks which step to drop or merge.

### Fixed
- The done circle on steps (Now, Next, Later) takes clicks in a 32 pt area around it, not only on the small circle.

## [0.12.1] - 2026-12-14 (build 25)

### Fixed
- Opening Settings froze Orbit at 100% CPU, and it froze again on every launch after that. The menu bar switch no longer binds `MenuBarExtra(isInserted:)` to `@AppStorage`.

## [0.12.0] - 2026-12-14 (build 24)

### Added
- Settings window (⌘,) with a switch to show or hide Orbit in the menu bar, and the version.
- Gear button in the menu bar panel footer that opens Settings.

## [0.11.3] - 2026-12-13 (build 23)

### Fixed
- The ✦ line over "Since you looked" names what changed ("1.1.1 · Calmer Today header, bedtime day line") instead of "Vivi 1.1.1 updates". Log lines reach the model without their version, build, branch and commit prefix; the version is put back from the lines, never from the model, and an answer that says nothing besides version numbers is dropped.
- The Overview brief's "done" part no longer copies an example version from its own prompt; an answer with a version number not in the log is dropped.

## [0.11.2] - 2026-12-13 (build 22)

### Changed
- Menu bar icon is a bold O with the planet cut into its stroke; the alert dot stays at its top right.

## [0.11.1] - 2026-12-13 (build 21)

### Changed
- Menu bar panel redesigned: "Today" header with an accent glow, a row of app rings (a dot marks an expiring build), the brief, a "Needs you" tile with each app's step, flag chips and round action buttons, and a "Moving along" tile for the rest.
- Menu bar icon is Orbit's own ring with a small planet; a dot appears at its corner when a phone build expires soon or has expired.

## [0.11.0] - 2026-12-13 (build 20)

### Added
- Phone build expiry: an iPhone build installed from Xcode (`local` or `debug` in the install log) shows days left on its device row; amber on its last two days, red once expired. The Overview card and the menu bar flag it too. TestFlight and Mac builds don't expire this way.
- Ready to ship: "3 to ship" when develop has commits main lacks, on the app header, the Overview card and the menu bar. Hover shows uncommitted files and unpushed commits too. Git is read without locks, never fetched, and read again when Orbit comes to the front, an action ends or the menu bar panel opens.
- Menu bar item: today's brief, heads-up flags, steps waiting on you, and each active app's actions. An action not approved yet opens the app page, where the approval sheet asks first.

### Changed
- The main window is a single window; closing it keeps Orbit in the menu bar.

## [0.10.4] - 2026-12-13 (build 19)

### Fixed
- Sheet buttons (Done, Run, Cancel, Close) sit flush right in one shared footer, with an optional hint on the left.
- Sidebar rows no longer jump when an app is opened: the order shown is saved, and new apps join at the end.

## [0.10.3] - 2026-12-13 (build 18)

### Changed
- Links sheet in the approved B look: two columns of icon, title and address, a pin on pinned links, no sections or dividers. Drag a link onto another to move it there; pinned links stay first.
- The path is one smooth line through the dots with slight curves; no flat steps at each dot. A finished roadmap climbs gently to "All done".

## [0.10.2] - 2026-12-13 (build 17)

### Changed
- "N more" / "order" in Links opens a centred sheet with every link (drag to reorder, Done or Esc closes) instead of a small popover by the button.
- Shared: Monthly/Yearly sits in the toolbar row next to search.
- Pages don't scroll or bounce when everything fits.

## [0.10.1] - 2026-12-13 (build 16)

### Changed
- Shared header drops the app icon stack; "Per app" shows how many apps share.

## [0.10.0] - 2026-12-13 (build 15)

### Added
- Overview brief (✦) under "Projects": what waits on you first, then what got done lately, from Apple's on-device model. Built from the first @you step of up to three active apps and the four newest log lines of the last three days; cached until those change.

### Changed
- Shared page header: tagline, icon stack of the sharing apps, services count, "without a price" in amber, "each app" share, and the period switch behind a hairline.
- Monthly/Yearly switch is a quiet capsule in Orbit's own look (was the blue system control), everywhere it shows.
- Every screen fits a 1726 × 987 window without scrolling: Shared has three columns (services, per app, links and accounts); the app page has tighter top and column spacing.

## [0.9.0] - 2026-12-13 (build 14)

### Added
- Link groups (Store, Backend, Design, Docs, Analytics, Site, Code, Other) as chips above the links; a chip filters them. Known services are grouped by address; Apple's on-device model sorts the rest. Right-click a link → Group to move it; kept on this Mac only, cards are never written.
- "Since you looked" gets a one-line headline (✦) from Apple's on-device model when there are two or more new lines. Cached per set of lines; hidden on a Mac without Apple Intelligence.
- Debug: `-seed -aiCheck` prints the model's groups and headline for the Vivi seed card.

## [0.8.0] - 2026-12-13 (build 13)

### Added
- Real app icons in the sidebar (inside the progress ring), on Overview cards, next to the app page title and on the Shared page. Found from the installed Mac app, else the repo's AppIcon set; blank placeholders and missing icons fall back to the accent dot.
- Links popover ("N more" or "order"): every link, pinned first, drag to reorder; the order is written to the card.
- Overview link icons show the link's title and address on hover.

### Changed
- Shared page: ring split by app share with the total inside, page glow, tinted service cards with app chips and "$x each", a Per app panel with share bars, links as rows, accounts in a card.

### Fixed
- The Now card title no longer shrinks to one line when the description is long.

## [0.7.2] - 2026-12-13 (build 12)

### Fixed
- Pages lagged: the breathing glows (Now dot, sidebar dots, all-done check) redrew the whole window every frame, ~25% CPU while idle. Core Animation runs them now; idle CPU is 0%.
- Opening a step no longer selects its description.

### Changed
- Up to 12 links on the app page (was 18), so the page fits without scrolling.
- Step descriptions show as text with clickable links (`[title](url)` or a bare address, shown short); the pencil edits. "+ Add link" opens the link field.

## [0.7.1] - 2026-12-13 (build 11)

### Changed
- Links show as rows with icon, title and address, two to a row, up to 18 on the page (pinned first). The rest open from "N more" in a popover of the same rows. Icon tiles and the hover tag are gone.

## [0.7.0] - 2026-12-13 (build 10)

### Added
- Costs show Monthly or Yearly (switch in the costs popovers and on Shared). A price entered in the other period says "as set", e.g. "$8 / yr as set".
- Step descriptions and sub-steps show on Now, Next and Later: `- [ ]` lines as checkboxes, `- ` lines as bullets, "+N more" past the space.
- Hovering a link shows its full title and address.
- An opened step shows its description as text under the title, edited in place (no "Note" box).
- "N more" links open in place under the pinned icons, two to a row with their address.

### Fixed
- "+N more" in Later did nothing; it now shows the hidden steps.
- The ⌘K button had no room on the left of its pill.

## [0.6.0] - 2026-12-13 (build 9)

### Added
- App icon: the path line with two done checks and the glowing Now dot, in layered Liquid Glass.
- Clicking a dot on the path opens that step (note, link, owner) instead of ticking it. Done steps say "Done" and offer Reopen; the "N done" menu opens a step the same way.

### Changed
- A new window opens large and centred (most of the screen).
- The all-done path climbs evenly to "All done" instead of waving.
- The Debug build is named "Orbit Dev", so Spotlight and Launchpad can't open it by mistake.

## [0.5.0] - 2026-12-13 (build 8)

### Added
- All done: when no step is open, the path shows the last five finished steps and ends on a glowing "All done" check, and the Now card becomes "All clear" with "Add the next step" (the whole card adds a step). The same on the Overview.
- Debug sample card with every step done.

### Changed
- Rings and the path line draw in about twice as fast, and the path dots follow each other quicker.

## [0.4.1] - 2026-12-13 (build 7)

### Fixed
- Selecting an app could push the sidebar sideways and cut it off: the selected fill made the row wider than the sidebar. It now reaches past the row without widening it.

## [0.4.0] - 2026-12-13 (build 6)

### Added
- Sidebar order is yours: apps stay where they are and you drag them to reorder (within Active and within Resting). New apps join at the end.
- Overview cards, Next and Later steps, link icons, path dots and "Since you looked" lines arrive one after another when a page opens.
- Cards glow in their colour under the pointer; every clickable thing shows the pointing hand.

### Changed
- The sidebar draws its own selected row in the app's colour, kept inside the row, instead of the system blue; it slides between rows.
- Overview cards all have the same height; a card with no open step says so.

## [0.3.0] - 2026-12-11 (build 5)

### Added
- Motion: Overview cards, the Now card and Next steps lift toward the pointer with a rim in the app's colour; link icons and path dots pop; Later and device rows light up.
- Progress rings fill and the done part of the path line draws in when a page opens; the Now dot and the "updated" dots breathe slowly.
- Ticking a step fills and pops the circle before the step moves; lists reflow smoothly; pages fade in and the page light changes colour softly.
- Reduce Motion keeps highlights and drops movement.

## [0.2.2] - 2026-12-11 (build 4)

### Fixed
- App page in a window wider than 1440: Now, Next and the gaps grow with the window in the design's proportions instead of leaving all extra space to the right column; the Now card keeps its shape.

### Added
- Debug `-size WxH` for snapshots at a real window size.

## [0.2.1] - 2026-12-11 (build 3)

### Changed
- Two or more done steps fold into one "N done" stop on the path line; its menu reopens any of them.

### Fixed
- Claude Artifact links show the design tile instead of two letters of their title.

## [0.2.0] - 2026-12-11 (build 2)

### Added
- Keep on top: right-click an app in the sidebar or on the Overview to pin it; pinned apps come first in the order they were pinned and show a small pin in the sidebar.
- Apps are ordered by latest work: the newest of the repo's last commit, the card's last change and the last time the app was opened in Orbit; opening an app moves it up. Active apps come before resting ones.

### Changed
- Overview: the first app is shown like its app page (big ring, name, state, path line, Now card, page glow in its accent); the rest are compact ring cards, resting ones dimmed after active ones.
- Sidebar: each app has a small progress ring instead of a dot, and the selected app glows softly in its accent.

### Removed
- The 3×2 Overview tiles.

## [0.1.0] - 2026-12-11 (build 1)

### Added
- Project skeleton: XcodeGen project, `OrbitCore` package, Makefile, bundled seed cards, off-screen snapshot (`-snapshot`).
- Card format: parser, line-based writer and edits that keep every other byte; `-roundtrip` check.
- `CardStore` (load, watch, edit through file coordination, "updated" and "since you looked"), repo reads, install log, costs.
- Sidebar (Overview, Shared, active and resting apps, monthly total) and the Overview tiles; theme and shared components. Seed runs work on a scratch copy of the sample cards.
- App page: progress ring, figures, "Since you looked", path line, Now / Next / Later (capped, "+N more"), Devices with actions, Links, Notes and "Open in Obsidian".
- Editing on the app page: tick steps, add a step (the 9th asks which step to drop or merge into), drag steps between Now, Next and Later, step popover (owner, note, link, Mark done, Move to Now, delete), add link (a 7th pin names the link that moves to More), notes; app and all-apps cost popovers with price editing; Shared page.
- Actions: a card's commands run from Devices (`/bin/zsh -ic`, repo folder, stdin closed) with the latest output line, Stop, and the full output in a sheet; the first run and any changed command ask for an OK first. `make actioncheck` checks the runner on the seed copy.
- ⌘K palette over any page: apps, links, services and open steps; ↩ opens the link or the app, ⌘↩ the app page, ⌘C copies the link.
- Glass action buttons in Devices (the first one in the app's accent); "‹ Projects" in the toolbar while the sidebar is hidden.

### Fixed
- Review fixes before 0.1.0: an action approval also holds the repo folder; links open only with http, https or obsidian; seed cards point at scratch folders with echo-only actions and ship in Debug only; `-seedFolder` must sit in the scratch folder; reopening a done step past 8 open asks which step to drop; a cap drop and its add (or reopen) are one write; edits save off the main thread and install lines load with the cards; the notes editor refuses notes changed in another app and deleting a note takes its indented lines with it; repo figures reload with the cards; a same-value edit no longer shows an error; `make release-check` builds Release from the working tree.
