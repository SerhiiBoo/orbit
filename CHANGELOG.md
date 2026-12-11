# Changelog

All notable changes to this app. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow semver, with the build number in brackets.

## [Unreleased]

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
