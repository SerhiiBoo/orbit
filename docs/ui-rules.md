# UI rules

Rulings that apply across the app. One line each: what to do, then why. Newest wording wins.

## Calm
- No counts, red badges, "blocking" tags or stats bars. Attention comes from change: an accent "updated" dot or outline, a grey "outdated" word. — Serhii rejected the busy versions as information overload (2026-12-11).
- Every list on screen has a cap (12 open steps, 6 pinned links, 3 "since you looked" lines); the rest sits one click away. — Agents write the cards; caps stop them flooding it.
- Lines agents wrote that Orbit can't read show as "1 line not read" in quiet grey next to "Open in Obsidian" (under Accounts on the Shared page), only when there are some; a click shows each line and why. Never red, and never for text kept on purpose. — Serhii picked A, 2026-12-28.
- A missing value says what to do ("set price" in amber), never shows a fake one.
- Exception to "no counts, no red": missing keys show red with a count ("3 missing" in the app header, "3 keys missing" on the Overview card and menu bar, a red key count on the sidebar row). A missing key blocks a feature in production, so it must stand out. — Serhii asked for it and picked header figure + Keys page (1d) and Overview + sidebar count (2b), 2026-12-15.

## Native first
- Sidebar, toolbar and popovers are native (`NavigationSplitView`, system toolbar, `.popover`); the approved look sits on top.
- Order: pinned apps first in pin order, then by latest activity (repo commit, card change, last opened); the first is the focus block. — Serhii, 2026-12-11
- A pinned app that is resting stays under Resting in the sidebar; pinning never moves it into Active. — Serhii, 2026-12-13
- The sidebar never reorders itself: it keeps the order Serhii dragged; new apps join at the end. The Overview keeps the activity order above. — Serhii, 2026-12-13
- All steps done: the path shows the last five done steps ending on a glowing "All done" check; the Now card is "All clear" and is itself the "Add the next step" action. — Serhii picked A, 2026-12-13
- A click on a step (row or path dot) only opens it; ticking and reopening are explicit buttons, so a stray click changes nothing. App icon is the path (option B). — Serhii, 2026-12-13
- App page header: ring, icon, name, state and the four figures only; the app name is never cut, the figures go two by two first. "Since you looked" sits under the Now card, which is as tall as its step needs. — Serhii picked layout 1, 2026-12-29
- Selected sidebar row: Orbit's own fill in the app's colour, kept inside the row; never the system blue selection. Every clickable element shows the pointing hand. — Serhii, 2026-12-13
- Glass only on floating controls (sidebar, toolbar, buttons); content stays on plain cards.
- With the sidebar hidden, the toolbar shows "‹ Projects"; never a custom back control inside the content.

## Data
- Don't invent data: no default value saved as if someone entered it.
- Designs are drawn at 1440 × 900; wider and narrower windows scale the columns in the drawn proportions, never one column taking all the extra space. Check parity at Serhii's window too (`-size 1726x987`). 2026-12-11.
- Every edit writes the card file at once; no Save button, no unsaved state.
- An action that runs a command shows the exact command the first time and whenever it changed.
- Popovers open on a click only, never on hover (Serhii, 2026-12-28).
- Every "+N more" opens its items, never a plain menu or a dead label (2026-12-13).
- Links are rows with icon, title and address, two to a row, up to 12 on the page with pinned first; the rest open from "N more" in a popover of the same rows (2026-12-13).
- Every screen fits Serhii's window (1726 × 987, saved `NSWindow Frame`) without scrolling; check each changed screen with `-size 1726x987` (2026-12-13).
- AI output (Apple on-device) is marked with ✦ and kept on the Mac; it never writes a card, and anything Serhii picks by hand beats it (2026-12-13).
- Costs follow one Monthly/Yearly switch everywhere; a price entered in the other period says "as set" (2026-12-13).
- Charts use the shared glow line (`GlowLineChart`): no grid, no axis numbers, key figure large above (2026-12-15).
- Heads-up flags: an iPhone build from Xcode (`local`/`debug`) expires 7 days after install, amber on its last two days, red once expired; "N to ship" = commits on develop not on main. Shown on the device row, app header, Overview card and menu bar; Overview cards drop the cost before a flag (2026-12-13).
- Yearly renewals are a grey line with a calendar icon ("X renews next month · $99"), from the month before through the renewal month: under the app header, and above "Needs you" in the menu bar. Never amber or red, not a heads-up flag, never names a day; a shared service shows once in the menu bar. — Serhii picked A, 2026-12-28.
- Key dates (`expires:` in secrets.yml): amber from 30 days before, red once expired, amber when the date can't be read. The key's row shows a ring that empties over the 30 days (B); the band, card pill, app header, Overview card and menu bar say "1 expiring" or "1 expired". Missing keys come first and alone get the red glow, red card border and sidebar count. — Serhii picked B, 2026-12-28.
- Repo reads never take git locks or fetch; they run again when Orbit comes to the front, an action ends or the menu bar opens. No polling (2026-12-13).
- The menu bar runs only actions already approved; anything else opens the app page so the approval sheet asks (2026-12-13).

## Copy
- Owner words are "you" and "agents"; the roadmap words are Now, Next, Later.
- Users see "Overview", "Shared", "Since you looked", "per month"; never internal names (card, frontmatter, shared id).
