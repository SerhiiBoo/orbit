---
name: Postboard
status: active
accent: "#7B83FF"
repo: /private/tmp/claude-501/orbit-seed-repos/postboard
note: projects/postboard.md
updated: 2026-12-10
state: 0.15.3 on iPhone and Mac. Shared accounts are next.
shared: [apple-developer, claude]
devices: [iPhone Air, Mac]
---

## Roadmap
- [ ] Build shared accounts, iCloud sync port (1.0.0) @agents
- [ ] Deploy CloudKit Production schema @you
  Required before TestFlight; the Account entity came in 0.4.0.
  https://icloud.developer.apple.com/dashboard
- [ ] Decide purging soft-deleted rows @you
  Removed images keep using iCloud space; decide before the Production schema deploy.
- [ ] Hand-check keyboard on the Mac @you
- [ ] Check two-device sync on the phone and Mac @you
- [ ] TestFlight @agents
- [x] Shared accounts design approved @you
- [x] Plan look: date tiles on iPhone and Mac (0.15.2, 0.15.3) @agents
- [x] Single editor, Threads-style parts, copy everywhere (0.7.0 to 0.15.1) @agents

## Log
- 2026-12-11 Shared accounts plan written: worktree, starting revisions, safe first upload
- 2026-12-10 0.15.3 shipped to iPhone and Mac: Mac date tiles
- 2026-12-09 0.15.2 Plan date tiles

## Links
- [CloudKit Console](https://icloud.developer.apple.com/dashboard) #pin
- [App Store Connect](https://appstoreconnect.apple.com) #pin
- [Postboard look options canvas](https://claude.ai/artifact/R1LupPACEfRFhZWPcNGHUt) #pin
- [Apple Developer identifiers](https://developer.apple.com/account/resources/identifiers/list)

## Accounts
- Apple team: 7SVX3S6K79, bundle app.postboard.ios, iCloud.app.postboard.ios
- Social: Threads, X, Instagram

## Services
- iCloud / CloudKit · SwiftData mirroring, no server · from 2025-11 · $0

## Notes
