# Underlayer UI findings — round 3 (FINDER pass)

**Date:** 2026-11-29
**Build:** server already running at `http://localhost:9200/`, repo HEAD `9ae6037` (r2 binary, regenerated static pages), throwaway DB and learner `ui-audit-45105@test.dev` / `AuditPass123!` (name "UI Audit", username `ui_audit_2`). I did not kill, rebuild or redeploy the server. Work tree was clean at start; the only file I added is this report. Screenshots are in `build/ui-audit-round-3/` (gitignored).
**Standards applied:** `docs/learner-first-mandate.md` and `docs/ui-ux-design.md`.
**Constraint:** no source edits, no commit, no push.

## How I tested

- **Viewports:** desktop 1038×799 and mobile 420×900 via `Emulation.setDeviceMetricsOverride`. I measured `document.documentElement.scrollWidth` against `window.innerWidth` on every page I visited (home, courses, course landing, lesson, search, dashboard, today, settings, review, progress, bookmarks, notes, path, certificates, profile public/private, onboarding, sign-in/register, support, all six guide pages, and three 404 variants). All *closed-page* layouts were at 420px exactly; only the **open** mobile Menu overflowed (UI-3-02).
- **Signed in locally** through `/api/auth/login` from browser JS (HttpOnly cookie; the account iframe is CSP-blocked on localhost, so the real account ceremony was not driven). `/api/auth/me` returned the throwaway learner throughout.
- **Signed-in flows driven:** dashboard; Today (build → rapid triple-click → Mark done → Done for today → reload); all five Settings tabs (label-click focus test, Profile save, visibility public→private round-trip, Account save + reload, Learning preferences save, FSRS retention save, Export JSON, malformed import, exported-object import, bare-weights import, Your data JSON export, deliberately wrong typed account-deletion confirmation); `/u/ui_audit_2` public and private; lesson journey all 9 steps twice (energy check-in, takeaway field, recall gates, quiz wrong→correct on two quizzes, helpful Yes/No, pause → reload → resume, deep dive, hint ladder, reveal answer); onboarding all steps twice (choices, Back, Skip, all six diagnostic questions answered, re-entry); search (plain, combined filters, out-of-range page, zero results, keyboard focus); catalog filters; More-menu keyboard traversal.
- **Error/edge states:** unknown lesson, unknown page, private/unknown profile, invalid username, FSRS malformed import, sign-in fallback + Retry, rapid triple-click on Build my day, CDP offline reload of a lesson.
- **Techniques:** AX tree + box models via CDP, computed styles/colors/font sizes, real coordinate clicks, `fetch` probing of the app's own APIs, a `fetch` hook for one UI save, `elementsFromPoint` to identify the exact coloured element, and screenshots for every finding.
- **Tool note:** `press_key("Space")` is unreliable in this harness; spaces were inserted with JS input events or `type_text` where needed.

## Round-1 / round-2 fix verification (at a glance)

Held: dashboard dev comments gone and identity present; settings Profile loads/saves via cookie and labels are clickable (clicking the text "Display Name" focuses `#display_name`); Account/Learning saves persist through reload; quiz wrong→correct is correctable with green feedback and the correct option highlighted; recall gates accept typed answers; helpful Yes shows "Thanks!"; sign-in placeholder appears at t=0 and the fallback returns in ~4s with a "Retrying sign-in..." state; search entities decoded, combined count grammar fixed, out-of-range page shows an empty state; catalog filters and counts update; lesson `<h1>` and finish recap present; deep-dive top bars are dark; hint ladder reveals a real answer; Today plan rows are links with "Mark done"; unknown lesson/private profile/unknown page use styled 404s; hidden fallback "Sign in" computes `display:none`; no horizontal overflow on any closed page at 420px.

Not held / incomplete: see the **Regressions** section (UI-3-01, UI-3-08, UI-3-09, UI-3-10) and UI-3-03 (same cookie-auth defect as UI-2-01 on six more pages).

## Findings — severity sorted

| ID | Sev | Page + viewport | Summary | Screenshot |
|---|---|---|---|---|
| **UI-3-01** | **P1** | All shared-nav pages, 420px (confirmed on dashboard, today, settings, courses, lesson, search, 404) | Signed-in header collides: brand / "UI Audit" / clipped **"Sign o"** / "Menu" overlap; Sign out is cut off and the Menu extends past the viewport | `02-dashboard-mobile-420.png`, `03-mobile-_today.png` |
| **UI-3-02** | **P1** | `/dashboard` → Menu open, 420px | Opening "Menu" places the nav panel off-screen at x≈320–466, overlapping the brand and page title; the document scrolls to 466px and links are clipped | `72-mobile-menu-open.png` |
| **UI-3-03** | **P1** | `/bookmarks`, `/notifications`, `/certificates`, `/achievements`, `/streaks`, `/learning-path`, desktop | Cookie-only sessions send an empty `Authorization: Bearer`, so the pages show "Please sign in", "Could not load…", "Failed to load…", a false empty streak and **"undefined achievements earned"** although the APIs return 200 with the cookie | `68-bookmarks.png`, `66-notifications.png`, `67-certificates.png`, `64-achievements.png`, `70-streaks-api.png` |
| **UI-3-04** | **P1** | `/settings` → Spaced repetition, desktop | "95 percent" is offered but rejected by `/api/fsrs/params` with the self-contradictory "target_retention must be between 0.80 and 0.95"; `/api/review/due` stays at 0.9000 | `16-fsrs-save-95-error.png` |
| **UI-3-05** | **P1** | `/settings` → Spaced repetition, desktop | Export→import round-trip is impossible: Export emits an object (`{w, target_retention, daily_review_cap}`), Import accepts only a bare weights array and rejects the exported object, while the UI error text advertises "exported object" | `17-fsrs-import-malformed.png`, `18-fsrs-import-exported-object.png`, `19-fsrs-import-weights.png` |
| **UI-3-06** | P2 | `/today`, desktop + mobile | A built plan (and its "Done"/"Saved for today" state) disappears on reload; no persistence in the API or localStorage, contradicting "nothing is lost" | `04-today-built.png`, `07-today-finished.png` |
| **UI-3-07** | P2 | `/achievements`, `/streaks` and More menu, desktop | Gamification remains prominent: nav links to Achievements/Streaks, badge language, and pressure copy ("Keep the habit alive… Day one is the hardest — and the most important") contradict the learner-first mandate | `64-achievements.png`, `65-streaks.png`, `63-more-menu-keyboard.png` |
| **UI-3-08** | P2 | Lesson deep dive, desktop + 420px | Exercise controls remain light-on-dark (white buttons, grey inputs); the empty second ribbon bar and ~230px blank band under the lesson header survive the r2 dark-theme fix | `35-lesson-hint-ladder.png`, `34-lesson-deep-dive.png`, `22-lesson-arrival.png` |
| **UI-3-09** | P2 | Lesson steps 1–9, desktop | The journey ribbon's objective (`.journey-purpose`) is rendered in error orange `rgb(255,88,51)` on every step; the arrival copy itself is correctly white, so the two states disagree | `25d-lesson-low-energy-objective.png` |
| **UI-3-10** | P2 | `/settings`, lesson deep dive, desktop | Settings still has no `<h1>` (headings start at H2); dynamically built `.exercise-input`s have no label at all and fill-blanks use `aria-label="?"` | `53-settings-labels.png` (r2) / `37-lesson-hint-after-clicks.png` |
| **UI-3-11** | P2 | `/help`, `/faq`, `/about`, `/privacy`, `/terms`, `/shortcuts`, desktop | Signed-in guide pages still have their own minimal nav with no "UI Audit" identity and no Sign out; the copy now matches reality, so this is the nav half of UI-2-12 | `57-help-signed.png` |
| **UI-3-12** | P2 | `/u/ui_audit_2` (public), desktop | The proof page explains that sharing "uses the existing `/api/progress/shared/:token` endpoint" but offers no share button, link or token — a promise with no control | `11-public-profile.png` |
| **UI-3-13** | P2 | `/today`, `/no-such-page`, search focus, desktop | Visual-system drift: "Build my day" is blue while other primaries are orange; the 404 nav identity is blue/underlined and touches "Sign out"; search focus ring is blue where other controls use orange; plan label renders "15 Min" from "15 min" | `03-mobile-_today.png`, `55-page-404.png`, `49-search-focus.png` |
| **UI-3-14** | P2 | Lesson step 2 recall gate, desktop | The instructional message is shown in the error-tinted box and says "use **'I am stuck - show me'**", while the actual button reads "I'm stuck - show me"; the mismatch and red tone frame a normal retrieval step as a mistake | `27-lesson-step2-empty-hadit.png` |
| **UI-3-15** | P2 | `/onboarding` → Skip diagnostic, desktop | After choosing "Skip this step" the loading screen says "Building your route / **Reading your answers...**" although no diagnostic answers were given | `43-onboarding-after-skip.png` |
| **UI-3-16** | P2 | Lesson offline reload, desktop | A cached offline lesson loads its body but the nav reverts to "Sign in"; no offline identity or "Offline — progress saved here" indicator is shown | `62-offline-lesson.png` |

## Detail

### UI-3-01 — P1 — signed-in mobile header collision (regression of UI-2-03's header fix)
**Saw:** at 420px, nav shows `Underlayer`, `UI Audit`, a button whose visible text is cut to "Sign o", and `Menu`; the Menu pill starts over the Sign out button and its right edge leaves the 420px viewport. Reproduced on every page using the shared navbar; on `/no-such-page` even the desktop nav renders "UI AuditSign out" with no gap, and the identity link there is blue/underlined while the standard nav identity is plain white.
**Repro:** sign in → emulate 420×900 → `/dashboard` (or `/today`, `/settings`, `/courses`, lesson, `/search`, 404).
**Fix direction:** shared nav CSS (`content/src/lesson_nav_css.ch`, plus the 404/not-found stylesheet): hide/replace the identity text at <640px (avatar or initials), give the auth controls `gap`/`flex-shrink:0` and `white-space:nowrap`, reserve explicit space for the Menu toggle, and assert the nav's last child ends at `innerWidth` with no overlap. Do not clip "Sign out".

### UI-3-02 — P1 — open mobile Menu is off-screen
**Saw:** at 420px, clicking Menu sets `aria-expanded=true` but the panel sits at x≈320 with 146px-wide links, overlapping the brand and "Dashboard" heading; `scrollWidth` becomes 466 while the requested viewport is 420. Visible text is clipped ("Continue lea…"). Keyboard focus still traverses the menu, so this is purely layout.
**Repro:** 420px → `/dashboard` → tap "Menu".
**Fix direction:** in the mobile nav CSS, anchor `.nav-links` to the viewport (`position:fixed`/`absolute; right:0; left:0; width:100%` or `max-width:calc(100vw - 2*gutter)`), stack it below the header, and add a regression check that opening the menu keeps `scrollWidth === innerWidth`.

### UI-3-03 — P1 — cookie sessions break six signed-in pages
**Saw:** while `/api/auth/me` and each page's own API return 200 with the session cookie, the pages send `Authorization: Bearer ` with an empty token (no `localStorage.session_token` in a cookie login). Results: `/bookmarks` → "Could not load bookmarks / Please sign in and try again."; `/notifications` → "Could not load notifications…"; `/certificates` → "Failed to load certificates."; `/achievements` → literal **"undefined achievements earned"**; `/streaks` → "No activity yet" although `/api/streaks` reports `current_streak: 1`; `/learning-path` uses the same header pattern.
**Repro:** cookie login → visit any named page → compare with the API response from the same tab.
**Fix direction:** replace the six `Authorization: Bearer` builders (`web/src/pages_achievements.ch:157`, `pages_certificates.ch:95`, `pages_bookmarks.ch:84`, `pages_learning_path.ch:187`, `pages_notifications.ch:75`, `pages_streaks.ch:120`) with `credentials:'same-origin'` and no header, as was done for Profile/Settings. In `pages_achievements.ch` also make the count fall back safely (`Array.isArray(items) ? items.length : 0`) and render the API error instead of "undefined". Reword "Please sign in" branches: the learner *is* signed in.

### UI-3-04 — P1 — offered 95% retention is rejected
**Saw:** selecting "95 percent" and clicking "Save scheduling" issues `POST /api/fsrs/params?target_retention=0.95&daily_review_cap=20`, which returns `400 {"error":"target_retention must be between 0.80 and 0.95"}`; the UI shows that text, the dropdown stays on 0.95 and `/api/review/due` still reports `target_retention: 0.9000`.
**Repro:** `/settings` → Spaced repetition → Desired retention "95 percent" → Save scheduling.
**Fix direction:** widen the handler's upper bound to `<= 0.95` (or remove the 0.95 option if the engine deliberately caps below it); add a browser/gate assertion that saving each offered option changes `/api/review/due`'s `target_retention`.

### UI-3-05 — P1 — FSRS export cannot be imported
**Saw:** Export JSON produces `{ "w": [...21 numbers], "target_retention": 0.9, "daily_review_cap": 20 }`. Pasting that exact text into "Import Anki parameters" → `400 invalid FSRS parameters: expected a JSON array of at least 3 numbers`. Pasting only the `w` array succeeds ("Parameters imported."). Malformed text gives the same generic array error. The UI's empty-input message says "Paste an Anki weights array **or exported object** first", advertising the broken path.
**Repro:** `/settings` → Spaced repetition → Export JSON → paste export box into Import textarea → Import parameters.
**Fix direction:** make `/api/fsrs/import` accept the exported object (apply `w`, `target_retention` and `daily_review_cap`, with bounds checks), or change the UI to export an Anki-compatible array and remove the "or exported object" promise. Add a round-trip gate.

### UI-3-06 — P2 — Today plan is not persisted
**Saw:** Build my day → one item "Learn bytes / Mark done" → "1 of 1 steps done" → Done for today → "Saved for today: Learn bytes." After reload the page is back to "Nothing planned yet. Build your day to see what's due." and the complete button is enabled again; no `localStorage` key relating to a plan exists. Triple-clicking Build my day does not duplicate items (good), but the plan has no lifetime beyond the page view.
**Repro:** `/today` → Build my day → reload.
**Fix direction:** persist the generated plan + per-item done state per learner/day (server API or `localStorage` keyed by date) and restore it on load; keep "Missed a day? … nothing is lost" only if restoration is real.

### UI-3-07 — P2 — gamification still in the nav and lesson language
**Saw:** More menu contains "Achievements" and "Streaks" (and an "Alerts 1" badge). `/achievements` says "Badges you have earned… Complete exercises, build study streaks, and master concepts to earn badges." `/streaks` says "Keep the habit alive — a little every day builds mastery… Day one is the hardest — and the most important." Round 1 removed only the *settings toggles* (UI-1-15).
**Fix direction:** with the learner-first mandate, remove these nav entries/pages or reframe them as neutral progress information ("Days you studied", with no streak pressure or badges). Check `content/src/lesson_nav.ch` and `web/src/pages_achievements.ch`, `pages_streaks.ch`.

### UI-3-08 — P2 — deep dive still has light widgets and dead space
**Saw:** after Deep dive, `.ul-progress` and `.ul-tools` are correctly dark (`rgb(9,9,11)`), but exercise "Check"/"Conceptual hint" buttons compute to `rgb(255,255,255)` background / `rgb(17,24,39)` text and exercise inputs to grey `rgb(59,59,59)`; an empty dark rounded bar remains below the ribbon and ~230px of blank space separates the metadata from the first section. Same at 420px (no overflow).
**Fix direction:** extend the r2 dark-token pass (`content/src/lesson_engagement_css.ch`, `lesson_tools_css.ch`, `exercise_ui` styles) to `.exercise-check`, `.exercise-option`, `.exercise-input`; remove the empty bar and collapse the placeholder space.

### UI-3-09 — P2 — step objective still uses error colour (regression of UI-1-17's intent)
**Saw:** arrival's `<p class="journey-aim">` is `rgb(250,250,250)`, but in every journey step the equivalent line lives in `#ul-journey-purpose` inside the ribbon and computes to `rgb(255,88,51)`. The screenshot confirms bright orange text reading "In this step you will be able to explain: …" — the same error colour used for "Not quite" feedback. `document.elementsFromPoint` identified the exact element.
**Fix direction:** in `content/src/journey_shell.ch` / ribbon CSS set `.journey-purpose { color: hsl(var(--foreground)) }` (muted foreground), reserving orange for feedback. Add a theme-check assertion for the ribbon purpose.

### UI-3-10 — P2 — structural labels and heading (partial regression of UI-2-13)
**Saw:** `/settings` has five H2s and no H1. In the deep dive, `.exercise-input` elements have only placeholders ("Type your answer", "e.g. 0x40") and no `aria-label` or `<label>`; the statically rendered fill-blanks have `aria-label="?"`. The r2 fix table claimed exercise inputs were labelled and a11y buttons were ≥12px — only the latter holds (all seven are 12px).
**Fix direction:** add `<h1>Settings</h1>` (visually hidden if necessary); in `content/src/exercise_ui_build.ch:155-161,192-196` set `aria-label` from the exercise question, and replace `aria-label="?"` on `#fb-1/#fb-2` with "Number of bits in a byte" / "Largest value a byte can hold".

### UI-3-11 — P2 — guide pages lack identity/sign-out
**Saw:** signed in, all six pre-rendered guide pages show only Underlayer / Help / Shortcuts / FAQ / About. No "UI Audit", no "Sign out", no account link. `/help`'s body copy was correctly updated to "Open Sign in, then select Create account on the Wiqis account page…" and "Sign in" is a real link, so the copy half of UI-2-12 is fixed.
**Fix direction:** inject the shared nav identity client-side into the guide pages (they are in the frozen `web::App`), or make the intentional minimal-nav choice explicit with a "Back to Underlayer" link that carries the session context.

### UI-3-12 — P2 — public proof has no share action
**Saw:** `/u/ui_audit_2` renders empty-state counts and ends with "This record is read-only. Sharing a snapshot still uses the existing `/api/progress/shared/:token` endpoint; nothing here follows, messages or feeds another learner." There is no share button, generated link, token or certificate action anywhere on the page.
**Fix direction:** either add a "Copy a read-only link" control that calls the existing endpoint, or remove the sharing sentence until an affordance exists. The current text invites an action the UI cannot perform.

### UI-3-13 — P2 — visual-system drift
**Saw:** Today's primary action is a blue `.btn btn-primary` (`#3b82f6`-family) while the rest of the fleet uses orange `rgb(255,88,51)`; search's focused primary button uses a blue ring; the 404 identity link is blue and underlined and touches the grey Sign out button; the plan label is written "15 min" in markup but rendered "15 Min".
**Fix direction:** route all `.btn-primary` and focus rings through the shared token stylesheet (the r1 search fix did this for one page); apply the same nav identity styling in the not-found stylesheet as in the shared nav; stop text-transforming the duration pill.

### UI-3-14 — P2 — recall feedback tone and copy mismatch
**Saw:** on step 2, pressing "I had it" with an empty field shows feedback in the error-tinted box: "Write a few words, or use 'I am stuck - show me' to see the answer." The actual button reads "I'm stuck - show me". The gate itself works once text is entered (r1 fix held), but a normal retrieval step is presented with error styling and a quoted string that doesn't match the control.
**Fix direction:** use a neutral informational token for this message and derive the quoted instruction from the button's label (or drop the quote). Keep the aria-live announcement.

### UI-3-15 — P2 — onboarding skip says "Reading your answers..."
**Saw:** after "Skip this step" on the diagnostic the intermediate screen reads "Building your route / Finding the best starting point for you. / Reading your answers..." although no diagnostic answers exist; the final route is always "Bytes and Binary · a good place to begin" even when the learner chose "I've written parsers" and 45 minutes.
**Fix direction:** branch the loading copy on skip ("Building your route / Starting you at the beginning…") and either honour the prior answers in the route label or stop implying personalisation.

### UI-3-16 — P2 — offline reload loses identity
**Saw:** with `Network.emulateNetworkConditions(offline=true)`, reloading the lesson serves cached body content but the nav reads "Sign in" instead of "UI Audit / Sign out" and the offline indicator stays hidden. This matches the r2 "not verified" note but is now directly observed.
**Fix direction:** make the offline indicator and identity client-resolved (session cookie/localStorage) rather than frozen in the cached HTML, or ship a static anonymous nav plus an explicit client-side identity hydration.

## Regressions (with original IDs)

| Original ID | What regressed | Round-3 ID |
|---|---|---|
| UI-2-03 | Mobile dashboard header: identity no longer separated; Sign out clipped and Menu overlaps | UI-3-01 |
| UI-2-04 | Deep-dive dark-theme fix did not cover exercise widgets or the empty bar/space | UI-3-08 |
| UI-1-17 | Arrival objective was fixed, but the in-step objective in the ribbon is still error-orange | UI-3-09 |
| UI-2-13 | Dynamically built exercise inputs remain unlabelled; only the 12px a11y buttons held | UI-3-10 |
| UI-2-01 (same class) | Cookie ignored by client-side `Authorization: Bearer` headers on six more pages | UI-3-03 |

Explicitly **not** regressed: UI-1-12 / UI-2-17 (search entities still decoded), UI-2-18 (hidden fallback Sign in still `display:none`), settings Profile label association and cookie saves, quiz wrong→correct colours, recall answer gate, helpful acknowledgement, 404 styling for unknown lesson/profile/page.

## Not verified

- **Real Wiqis account embed, Google/passkey sign-in and Retry success:** the account service's `frame-ancestors` CSP refuses `http://localhost:9200`; only the local placeholder/fallback/Retry feedback was exercised.
- **Paddle checkout / paid entitlement:** `paid_gating_enabled: "off"`; no payment flow driven.
- **Real share-token route:** the proof page contains no token to follow (UI-3-12).
- **Actual account deletion:** only a deliberately wrong confirmation phrase was submitted; the throwaway account is intact (`/api/auth/me` still 200).
- **Android client:** out of scope.
- **OS-level accessibility preferences:** 200% zoom, high-contrast and reduced-motion OS settings were not emulated; only the in-lesson a11y toggles and computed focus rings/contrast were inspected.
- **`file://` static pages:** only CDP offline reload of the served lesson was driven.
- **Multiple plan items on Today:** the throwaway learner has only one due concept, so the per-item Mark done control was driven with one item; rapid triple-click produced no duplicates.
- **Exhaustive console-error hooking:** no JS error hook was installed on all pages; no console errors were observed in the flows driven.

## Summary by severity

| Severity | Count | IDs |
|---|---|---|
| P0 (blocking) | 0 | — |
| P1 (serious) | 5 | UI-3-01 … UI-3-05 |
| P2 (polish) | 11 | UI-3-06 … UI-3-16 |
| **Total** | **16** | (4 regressions / recurrence of earlier IDs) |

## Round 3 — fix results (2026-11-29)

All 16 findings were fixed in source and re-driven in a real browser at 1038×799
and 420×900 where the finding named a viewport. The server was killed and
rebuilt to `build/underlayer-ui-r3e.exe` (`chemical.mod -o … -bm-modules
--no-cache`, exit 0), restarted on port 9200 with the disposable
`build/verify-ui-r3.db`, `COURSES_DIR=./courses`,
`PUBLIC_BASE_URL=http://localhost:9200`; static ELF pages were regenerated
(25 pages, 25 journey-injected). Proof images are in
`build/ui-audit-round-3-fixed/` (gitignored). **Nothing was committed and
nothing was pushed.**

| ID | Disposition | Files changed | Screenshot proof | Gate / browser evidence |
|---|---|---|---|---|
| UI-3-01 | FIXED | `content/src/lesson_nav_css.ch`, `content/src/lesson_identity.ch` | `01-dashboard-1038.png`, `12-dashboard-420.png` | 420px: `scrollWidth === innerWidth === 420`; no nav element outside the viewport; exactly one identity (`UI Audit` initials chip) + one `Sign out`, both fully on screen; identity chip `x162-198`, Sign out `x204-276`. `theme_check` 56/56 |
| UI-3-02 | FIXED | `content/src/lesson_nav_css.ch` | `13-menu-open-420.png` | Menu open: `aria-expanded=true`, panel `x0-420` at `innerWidth=420`, `scrollWidth=420`, zero clipped links; panel is an absolute overlay, not a flex item. `theme_check` 56/56 |
| UI-3-03 | FIXED | `web/src/pages_achievements.ch`, `web/src/pages_bookmarks.ch`, `web/src/pages_certificates.ch`, `web/src/pages_learning_path.ch`, `web/src/pages_notifications.ch`, `web/src/pages_streaks.ch` | `02-cookie-*.png` | All six client fetches now send `credentials:'same-origin'` with **no** Authorization header; browser JS confirms six APIs return 200 with the cookie; no "Please sign in"/"Could not load"/"undefined achievements earned"; count falls back with `Array.isArray`. Server auth/rate limits untouched: `security_check` 73/73, `anonymous_surface_check` 0 failures |
| UI-3-04 | FIXED | `web/src/handlers_settings.ch` | `05-fsrs-95-saved.png` | Epsilon at the inclusive 0.95 bound; browser selects 95 → "Scheduling saved." and `/api/review/due` reports `0.95`; 0.80/0.90/0.95 all round-trip. `fsrs_roundtrip_check.py` 10/10 (incl. 0.99 rejected) |
| UI-3-05 | FIXED | `web/src/handlers_settings.ch`, `tools/fsrs_roundtrip_check.py` | `06-fsrs-roundtrip.png` | Root cause: `number_token` read from the byte after the colon, so pretty-printed export (`"target_retention": 0.9`) parsed an empty token as 0. It now skips leading whitespace. Exact exported object → Import → "Parameters imported."; bounds still enforced. New gate asserts round-trip plus malformed/out-of-range negative plants |
| UI-3-06 | FIXED | `web/src/pages_today.ch` | `07-today-done.png`, `08-today-restored.png` | Plan, per-item done state and "Saved for today" are stored in `localStorage` keyed by day + local learner marker; reload restores 1 item, 1 finished row, progress "1 of 1 steps done." and the recap; rapid rebuild replaces rather than duplicates. `discovery_check` 0 failures |
| UI-3-07 | FIXED | `content/src/lesson_nav.ch`, `web/src/pages_achievements.ch`, `web/src/pages_streaks.ch` | `02-cookie-achievements.png`, `02-cookie-streaks.png`, `13-menu-open-420.png` | More menu now has one neutral "Study days" entry (no Achievements/Streaks). Achievement page says "no scores or badges"; Streaks page is "Days you studied" with no pressure copy and no current/longest-streak cards. No new gamification added; lesson chips/APIs left intact. |
| UI-3-08 | FIXED | `content/src/exercise_ui_css.ch`, `content/src/lesson_tools_css.ch`, `content/src/lesson_tools_boot.ch`, `content/src/journey_shell.ch` | `11-lesson-deepdive-dark.png`, `14-lesson-deepdive-420.png`, `16-deepdive-band-fixed.png` | Deep dive: `.exercise-input`, `.exercise-check`, `.exercise-option` all `rgb(9,9,11)` bg / `rgb(250,250,250)` fg at 1038 and 420; empty `.ul-tools` bar gets `ul-tools-empty` and computes `display:none` while its `hidden` attribute stays false (gate contract intact); ribbon→first-unit gap reduced 362px→272px. `theme_check` 56/56 |
| UI-3-09 | FIXED | `content/src/journey_shell.ch` | `09-lesson-step1-neutral.png` | `.journey-purpose` is `rgb(250,250,250)` on arrival and on later steps; orange is reserved for feedback. `theme_check` 56/56 |
| UI-3-10 | FIXED | `web/src/pages_settings.ch`, `content/src/exercise_ui_build.ch`, `content/src/bytes.ch`, `content/src/lesson_controls_js.ch` | `05-fsrs-95-saved.png`, `11-lesson-deepdive-dark.png` | `/settings` has `<h1>Settings</h1>` (visually hidden); `fb-1` = "Number of bits in a byte", `fb-2` = "Largest value a byte can hold"; every generated `.exercise-input` gets `aria-label` from the exercise question; placeholder `?` no longer becomes an accessible name. |
| UI-3-11 | FIXED | `web/src/pages_help.ch`, `web/src/pages_legal.ch` | `03-help-identity.png` | All six frozen guide pages inject a `.help-account-slot` from `/api/auth/me` with `credentials:'same-origin'`: signed in shows `UI Audit` + `Sign out` (also at 420px), anonymous shows exactly one `Sign in`. No frozen-page CSS/JS sink regression: `theme_check` 56/56, `seo_surface_check` 377/377 |
| UI-3-12 | FIXED | `web/src/pages_public_proof.ch`, `tools/proof_check.py` | (browser: `/u/ui_audit_2` text asserted) | The unbacked `/api/progress/shared/:token` promise is gone; the page says there is no share control. `proof_check --seed` 0 failures after the assertion was **reversed with a documented reason and a new negative plant** (selftest 5/5 plants rejected) — no gate disabled |
| UI-3-13 | FIXED | `web/src/pages_today.ch`, `web/src/pages_streaks.ch`, `web/src/search_assets.ch`, `web/src/responses.ch` | `04-404-identity.png`, `17-search-focus-orange.png` | Today primary is `rgb(255,88,51)`; search focus ring is `rgb(255,88,51)` + matching 18% shadow after a real click; 404 identity is `rgb(161,161,170)`, `text-decoration-line:none`, 6px gap to Sign out (identity CSS added to the scratch page); duration pill no longer capitalizes "15 min". |
| UI-3-14 | FIXED | `content/src/journey_actions.ch`, `content/src/journey_shell.ch` | `10-lesson-recall-neutral.png` | Empty recall answer now says `Write a few words, or use "I'm stuck - show me" to see the answer.` — quoted from the live button label; box border `rgb(39,39,42)` / bg `rgb(9,9,11)` (neutral), `aria-live` kept. `journey_quality_check` 369/369 |
| UI-3-15 | FIXED | `web/src/pages_onboarding.ch`, `web/src/pages_onboarding_js.ch` | `18-onboarding-skip-neutral.png` | Skipping shows "Starting you at the beginning..." (no "Reading your answers"); final subtitle names the actual starting lesson without claiming a score. |
| UI-3-16 | FIXED | `content/src/lesson_identity.ch` | `15-offline-identity.png` | CDP offline reload of the cached lesson: `navigator.onLine=false`, nav still shows `UI Audit` + `Sign out` from a non-sensitive cached display name, and "Offline — progress saved here" is visible. No gated data or control is unlocked by the cache. |

### Build / test / gate evidence (final debug build)

- Server build: `chemical.mod → build/underlayer-ui-r3e.exe -bm-modules --no-cache` — exit 0.
- Static courses: `bash scripts/build_static.sh elf` — 25 pages, journey injected into 25.
- Tests: `tests/chemical.mod → ../build/tests-ui-r3.exe`, run → **138 passed, 0 failed** (no upstream Arc flake in this run).
- `journey_quality_check.py http://localhost:9200 --all --workers 8` — **369 passed, 0 failed**.
- `theme_check.py http://localhost:9200` — **ALL 56 CHECKS PASSED** (1 optional live-browser check skipped).
- `seo_surface_check.py http://localhost:9200` — **377 URLs consistent**.
- `security_check.py --port 9200 --db build/verify-ui-r3.db` — **ALL 73 CHECKS PASSED** on a freshly started server with `rate_limits` cleared. A warm-server run first failed only the throttle tests from leftover rate-limit state (same known condition as round 2), not from a source change.
- `anonymous_surface_check.py --base http://localhost:9200` — **0 failures** (94 GET routes, 4/4 gated pages).
- `anonymous_write_check.py --base http://localhost:9201 --db build/probe-ui-r3.db` — **0 failures** (61 non-exempt write routes) against a release-mode server (`UL_BUILD_MODE=release` + `UL_BUILD_COMMIT`/`UL_BUILD_COMPILER_VERSION`/`UL_BUILD_AT`, port 9201); that server was stopped afterwards.
- `quiz_parity_check.py http://localhost:9200 --workers 8` — **332 passed, 1789/1789 options explained**.
- `explanation_check.py http://localhost:9200` — **366/366 graded items traceable**.
- `verify_graded_banks.py --existing` — **61 existing, 0 problem items, 0 uncovered**.
- `course_landing_contract.py --base http://localhost:9200` — **35/35 parity, 0 failures**.
- `specimen_link_check.py --base http://localhost:9200` — **35/35 bundles, 0 failures** (served links not asserted by default — pre-existing, not changed).
- `metadata_check.py --base http://localhost:9200 --require-migrated` — **35/35, 0 failures**.
- `proof_check.py --base http://localhost:9200 --seed` — **0 failures**; `--selftest` rejects **5/5** plants including the new "share promise without control" plant.
- `support_link_check.py --base http://localhost:9200` — **0 failures** (pre-existing `/privacy` warning about no `support@wiqis.com`, out of scope).
- `discovery_check.py --base http://localhost:9200` — **0 failures**.
- `fsrs_roundtrip_check.py --base http://localhost:9200` (new gate) — **10 checks, 0 failures**, including negative plants for retention `0.99` and malformed JSON.

No gate was disabled or weakened. The only assertion changed is in
`tools/proof_check.py`: the old check *required* the page to name
`/api/progress/shared/:token`, which is exactly the promise with no affordance
that UI-3-12 removes; it now rejects that promise, with a positive fixture and
a new negative plant. No commit was made and nothing was pushed.

### Browser verification summary / environment limits

Real Chrome driven through CDP at 1038×799 and 420×900, signed in through the
app's own `/api/auth/login` from page JS. Explicit assertions held: no nav
element exceeds `innerWidth` and the open Menu stays on-screen; exactly one
auth identity (no duplicate "Sign in") on shared-nav pages and on the six guide
pages; the six cookie-only pages show real data with 200 APIs and no error
shell; FSRS 95 saves and export→import round-trips; Today survives reload with
its done state; the ribbon objective and the recall nudge use neutral colour;
deep-dive exercise inputs are dark and labelled. Screenshots are listed above.

Not verifiable locally (unchanged from the finder): the real Wiqis account
embed/Google/passkey ceremony (`frame-ancestors` CSP refuses localhost),
Paddle checkout (`paid_gating_enabled: "off"`), OS-level 200% zoom/high-contrast
and reduced-motion emulation, `file://` static pages, and the Android client.
One transient browser-daemon stall occurred while a lesson page with an early
tools-row MutationObserver was open; the observer was replaced with bounded
re-checks before the final build and all subsequent browser runs were clean.
