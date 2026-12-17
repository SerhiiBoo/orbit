---
name: Vivi
status: active
accent: "#FF7A59"
repo: /private/tmp/claude-501/orbit-seed-repos/vivi
note: projects/vivi.md
updated: 2026-12-11
state: 1.0 waits on App Store business setup and the Plus products.
shared: [apple-developer, cloudflare, claude]
actions:
  - id: testflight
    title: Send to TestFlight
    run: echo "would run: pets testflight"
  - id: phones
    title: Debug to phones
    run: echo "would run: pets deploy"
devices: [iPhone Air, iPhone Max, TestFlight]
---

## Roadmap
- [ ] Finish App Store Connect Business setup @you
  Paid Apps Agreement, bank account, tax forms. Apple checks for days, so it goes first.
  - [x] Paid Apps Agreement
  - [ ] Bank account
  - [ ] Tax forms (W-8BEN), [how to fill them](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information)
  - Trader status for the EU: https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements
  https://appstoreconnect.apple.com/business
- [ ] Create the 3 Plus products @you 📌
  Plus monthly, Plus yearly and Early Paws; each needs price, en + uk text, review screenshot.
  https://appstoreconnect.apple.com
- [ ] Personal-data reductions (server migration + app build) @agents
- [ ] Business, products, screenshots, review contact @agents
- [ ] Fill the App Review contact @you
  Name, phone and email on the 1.0 version page.
  https://appstoreconnect.apple.com
- [ ] Decide store screenshots @you
  Style C2 set still needs work; the opener needs a new Luna photo.
- [ ] Press Submit to App Review @you
  After the store build, screenshots and products are in; version 1.0.0, manual release.
  https://appstoreconnect.apple.com
- [ ] Apple approves Plus products, then plus_enforced on @agents
- [ ] Release 1.0.0 to the App Store @you
- [ ] Watch first-week crash and review reports @agents
- [x] Server retention sweep live @agents
- [x] App Store Connect listing filled (9 languages, age rating, privacy, review notes) @agents

## Log
- 2026-12-11 0.102.1 shipped: Add to the walk is a coral button
- 2026-12-10 Server retention sweep ran for the first time
- 2026-12-09 App Store listing filled in 9 languages
- 2026-12-05 Territory starter packs drawn, waiting for a look
- 2026-12-01 0.94.1 (212) sent to TestFlight

## Links
- [App Store Connect](https://appstoreconnect.apple.com) #pin
- [Business](https://appstoreconnect.apple.com/business) #pin
- [Apple Developer identifiers](https://developer.apple.com/account/resources/identifiers/list) #pin
- [CloudKit Console](https://icloud.developer.apple.com/dashboard) #pin
- [Supabase project](https://supabase.com/dashboard) #pin
- [Cloudflare dashboard](https://dash.cloudflare.com) #pin
- [Resend](https://resend.com)
- [PostHog (EU)](https://eu.posthog.com)
- [vivi (GitHub)](https://github.com/SerhiiBoo/vivi)
- [vivi-site (GitHub)](https://github.com/SerhiiBoo/vivi-site)
- [Vivi road to launch](https://claude.ai/artifact/1qaiXmwmu6Yqxde4cFrp1o)
- [Pet Page Design System](https://claude.ai/artifact/8heJHFzJFrk7E7xK2SRK6K)
- [Territory starter-pack maps](https://claude.ai/artifact/Ab86bvvEfEvrJA1NL4xKWJ)
- [vivipets.app](https://vivipets.app)
- [Privacy policy](https://vivipets.app/privacy)
- [Support page](https://vivipets.app/support)

## Accounts
- Apple team: 7SVX3S6K79, bundle app.vivi, iCloud.app.vivi
- Domain: vivipets.app
- Email: no-reply@vivipets.app (sign-in codes)
- GitHub: SerhiiBoo

## Services
- Supabase · accounts, Territory, edge functions · from 2025-10 · $0 to 2026-05 · $25/mo
- Domain vivipets.app · site and email · from 2026-02 · $8/yr
- Resend · sign-in code emails · from 2025-11 · $0
- PostHog EU · anonymous analytics · from 2026-06 · $0
- iCloud / CloudKit · sync between phones · from 2025-10 · $0
- Expo EAS · builds before the native app · from 2025-10 · stopped 2026-01 · $19/mo

## Notes
- Ask Albina for a fresh Luna photo before the screenshot round.
