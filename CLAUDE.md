# Orbit

Native macOS app (macOS 26+, SwiftUI, Swift 6): a calm window over all of Serhii's side projects. It reads
and writes markdown cards in the Obsidian vault (`~/brain/cards/`), shows each app's state, roadmap,
links, devices and costs, and runs each project's own deploy commands.
Design: `docs/superpowers/specs/2026-12-11-orbit-design.md`. Brain note: `~/brain/projects/orbit.md`.
UI rulings: `docs/ui-rules.md`. Approved screens and the spike that drew them: `docs/spike/` (git-ignored).

## Versioning

Semantic versioning. Source of truth is `project.yml`: `MARKETING_VERSION` (semver) and
`CURRENT_PROJECT_VERSION` (integer build). `Orbit.xcodeproj` is generated and git-ignored, never edit it.
Settings show `AppInfo.version`.

Every change that ships must, in the same change:
1. Bump `MARKETING_VERSION` by the largest level that applies: PATCH (fixes, polish, refactors), MINOR (new features, new card sections or fields older builds ignore), MAJOR (a card format change older builds would misread or damage on write).
2. Increase `CURRENT_PROJECT_VERSION` by 1.
3. Add a `CHANGELOG.md` entry under `## [x.y.z] - date (build N)`, grouped Added / Changed / Fixed / Removed.
4. Say so if the bump is MAJOR or the level was a close call.

Docs-only or tooling-only changes need no bump.

## Layout

- `OrbitCore/` — Swift package: card model (value types), line-based card parser and writer, `CardStore` (the only reader/writer of card files and bill logs: load, watch, edit), cost maths (own + shared split, month-by-month history), install log reader and build expiry, repo reads (git last commit, commits per month, `project.yml` version), keys (`secrets.yml` parser, Keychain, pushes), media folders, command runner.
- `Orbit/` — app target, UI only: `App/` (launch, model, routes), `Features/{Sidebar,Overview,AppPage,Shared,Costs,History,Keys,Media,MenuBar,Palette,Actions,Settings}`, `Shared/` (`Theme/` tokens, `Components/`, `AI/` on-device model), `Debug/` (seed cards, checks, off-screen snapshot).
- `project.yml` — XcodeGen source of truth. `Makefile` — build, run, snapshot, ship.

## Commands

`make help` lists the targets. Use them instead of typing the steps.

```bash
make gen                                   # xcodegen
make run ARGS="-seed -route app/vivi"      # Debug build, opened in the background
make shot ROUTE=app/vivi OUT=/private/tmp/claude-501/orbit.png   # off-screen PNG, -seed data
make ship                                  # main ← develop, export, Release build, replace /Applications/Orbit.app
```

- `-seed` reads the bundled sample cards (`Orbit/Debug/SeedCards/`), never `~/brain/cards/`. Agents always use `-seed`.
- `-route` pages: `overview`, `shared`, `shared/add`, `shared/rename` (`-draft <name>`), `history`, `history/<id>[/month|/total][/share]` (`all` for every app), `keys`, `palette` (`-query <text>`), `totals`, `app/<id>`; snapshots only: `menubar`, `settings`.
- `-route app/<id>/…`: `costs`, `costs/edit` (`-draft 30`), `costs/rename` (`-draft <name>`), `costs/bill`, `costs/stopped`, `add-step`, `step`, `path-step` (`-draft <step title>`), `add-link`, `more-links`, `notes`, `skipped` (lines not read; also `shared/skipped`), `cap` (`-draft <new title>`), `approve/<action id>`, `output`, `media`, `keys`.
- `-size 1726x987`, `-now 2026-12-13T10:00` (clock for build expiry, key expiry and renewals; cost figures stay on the real date), `-hideSidebar`, `-pin <id>`, `-demoRunning`. The rest are in `LaunchOptions`.
- `-snapshot <png>` (off screen, then quits; with `-shareImage` it writes the Cost history share image instead, `-shareLook wide|card|all`), `-dark`/`-light`.
- Snapshots never build the scenes (`MenuBarExtra`, `Settings`, commands). A scene change needs a live run: `open -g -n <Debug Orbit.app> --args -seed -openSettings -quitAfter 25`, then `ps -o %cpu -p <pid>`. `-quitAfter` exits even with a hung main thread.
- Branches: new work on `develop`; `main` is what is installed. Remote `origin` = `github.com/SerhiiBoo/orbit` (private).
- Signing: team `7SVX3S6K79`, bundle `app.orbit.mac` (Debug: `app.orbit.mac.debug`, "Orbit Dev"), no App Sandbox, hardened runtime.
- **No tests in this project.** Verify by building and running (snapshots for screens). `make roundtrip` checks card reading, writing and costs; `make actioncheck` the approval gate and command runner.

## Rules that matter here

- Media: images in `~/brain/media/<card id>/<category>/` (`MediaFolder` in OrbitCore); any folder name is a category. `-seed` draws sample images into `/private/tmp/claude-501/orbit-seed-media` (Vivi and Postboard; shoot Postboard, the seed Vivi page starts too slowly for a snapshot); `-route app/<id>/media [-draft <file>]` opens the media window or one image (drawn over the page in a snapshot), `-pickMedia` picks the first three; `-seed -mediaCheck` checks drops, copy, selection, trash and Undo.
- Keys: each repo's `secrets.yml` (format in `KeyManifestParser`; Vivi's is the example) lists the keys; values live only in the macOS Keychain (`orbit.<app>.<NAME>`, `orbit.shared.<group>.<NAME>`). Agents edit `secrets.yml`, never the Keychain, and read `~/brain/cards/<app>.keys-status.json`. Never print, log or pass a value as an argument; never read a target file's contents yourself. Optional `expires: YYYY-MM-DD` per key = its last working day: amber from 30 days before, red after it; a date that can't be read shows amber and keeps the key. After renewing a key, change its date too; the status file repeats the dates under `expires`. Seed dates follow `-now` (Vivi missing + expiring, Postboard expiring, Attiko expired + unreadable). `-seed` keeps sample keys under `orbit-seed.` and never calls Supabase; `-seed -keysCheck` runs the checks (throwaway Keychain items, seed repo files); `-route keys` and `-route app/<id>/keys` open the page and the sheet.
- Seed runs share scratch folders: run snapshots one at a time, never in parallel.
- Only `CardStore` touches card files. Every write re-reads the file and replaces only the lines it owns; unknown sections and text are kept byte for byte.
- Renaming a service goes through `CardStore.renameService` only, never a `CardEdit`: own bills match by name, so the card and `costs/<id>.log` change together. Shared bills match by id, which a rename keeps.
- Never write the `## Notes` section from code paths agents trigger; it is Serhii's. Never move a step marked 📌.
- Caps: 12 open roadmap steps, 6 pinned links, 20 log lines, state sentence ≤ 120 characters. A 13th step opens the cap sheet, which asks what to drop or merge; a 7th pin replaces the last one (on a card with more than six, every pin past the fifth), in one write. Orbit does not check the log and state limits; whoever writes the card keeps them.
- Orbit never takes focus by itself: no `activate` (except a click in the menu bar panel, which is Serhii asking for the window), snapshot runs set `.prohibited` and pump the run loop instead of `NSApp.run()`, Debug runs open with `open -g`.
- Commands from a card run only after Serhii approved that exact `run` text in that exact repo folder (stored per card and action in UserDefaults); a changed text or folder asks again.
- Card links open only with `http`, `https` or `obsidian` (`SafeLink`); anything else shows as text.
- `-seed` cards point `repo:` at `/private/tmp/claude-501/orbit-seed-repos/<id>` and their actions only `echo`; never point seed data at a real repo or deploy. Seed cards ship in Debug only.
- No passwords, keys or tokens in cards, seed data, logs or screenshots.
- No endless SwiftUI animation (`phaseAnimator`, `repeatForever`): it redraws the whole window every frame. Endless pulses use `PulseGlow` (Core Animation).
