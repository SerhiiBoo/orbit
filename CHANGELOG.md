# Changelog

All notable changes to this app. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow semver, with the build number in brackets.

## [Unreleased]

### Added
- Project skeleton: XcodeGen project, `OrbitCore` package, Makefile, bundled seed cards, off-screen snapshot (`-snapshot`).
- Card format: parser, line-based writer and edits that keep every other byte; `-roundtrip` check.
- `CardStore` (load, watch, edit through file coordination, "updated" and "since you looked"), repo reads, install log, costs.
- Sidebar (Overview, Shared, active and resting apps, monthly total) and the Overview tiles; theme and shared components. Seed runs work on a scratch copy of the sample cards.
- App page: progress ring, figures, "Since you looked", path line, Now / Next / Later (capped, "+N more"), Devices with actions, Links, Notes and "Open in Obsidian".
