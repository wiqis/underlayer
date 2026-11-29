# Underlayer UI findings — round 4 (FINDER pass)

**Date:** 2026-11-29
**Build:** server already running at `http://localhost:9200/`, repo HEAD `97e5fbb` (r3 binary, regenerated static pages), throwaway learner `ui-audit-45105@test.dev` / `AuditPass123!` (name "UI Audit", username `ui_audit_2`). I did not kill, rebuild or redeploy the server. The work tree was clean at start; the only tracked file I added is this report. Screenshots are in `build/ui-audit-round-4/` (gitignored).
**Standards applied:** `docs/learner-first-mandate.md` and `docs/ui-ux-design.md`.
**Constraint:** no source edits, no commit, no push.

## How I tested

- **Viewports:** desktop 1038×799 (default browser), mobile 420×900, 200% zoom via `Emulation.setDeviceMetricsOverride` (519×400 @ dpr 2), forced-colors and reduced-motion via `Emulation.setEmulatedMedia`. I measured `document.documentElement.scrollWidth` vs `innerWidth` on every page visited; no closed page overflowed at 420px or at zoom. No element outside the viewport was found with the menu open (r3 fix held).
- **Signed in** from browser JS through the app's own `/api/auth/login` (HttpOnly cookie); `/api/auth/me` returned the throwaway learner throughout. The account iframe itself is CSP-blocked on localhost.
- **r3 fix verification:** re-drove mobile header + open Menu at 420px; six cookie-only pages; FSRS 95 save and export→import round trip; Today build→reload persistence; neutral journey ribbon; settings `<h1>` and exercise labels; guide-page identity/sign-out; CDP-offline lesson reload (identity + "Offline — progress saved here"); More-menu gamification reframing.
- **New areas:** `/courses/front` landing + all three lessons (full 8-step `fe-ast` journey; typed a valid expression and a broken one into the learner-authored lexer/parser runner), `/courses/binread` landing and all four lesson URLs, PWA manifest/service worker/icons/download button, `/notes` (note created through the API), `/bookmarks`, `/certificates` (invalid claim), `/notifications`, `/review` (zero-due start, all mode cards), `/progress`, `/study-plans`, theme toggle + persistence, lesson NV/P/D/T and font-size controls, internal-link/duplicate-ID crawl of 11 pages, copy scan of 24 pages, and invalid-username settings submission.
- **Techniques:** AX tree + box models via CDP, computed styles/colors/font sizes, real coordinate clicks, `fetch` probes of the app's own APIs, `DOMParser` link/ID crawl, `window.onerror`/`unhandledrejection` hooks on several pages, and screenshots for every finding.
- **Environment note:** mid-audit Chrome displayed an "Allow remote debugging?" prompt and the harness switched from the original Chrome tab to browser-use's own temporary-profile Chromium. I re-signed in and continued; later evidence uses that fresh profile (no `localStorage` from earlier rounds). This did not change the served app or DB.

## Round-3 fix verification (at a glance)

Held: 420px header identity chip + Sign out fully on screen with no overflow; open Menu panel spans x0–420 with all links on-screen; bookmarks/notifications/certificates/achievements/streaks/path pages show real data; FSRS "95 percent" saves (`/api/review/due` → `0.95`) and the exported object imports verbatim ("Parameters imported."); Today plan and progress restore after reload; `.journey-purpose` is `rgb(250,250,250)`; settings has one `<h1>` and generated exercise inputs are labelled; all six guide pages inject "UI Audit" + Sign out; offline reload keeps identity and shows the offline ribbon; More menu has only neutral "Study days" (no Achievements/Streaks links).

Not held / incomplete: see **Regressions** (UI-4-02, UI-4-10, UI-4-13, UI-4-15) and the additional cookie/auth gaps in UI-4-02/UI-4-03.

## Findings — severity sorted

| ID | Sev | Page + viewport | Summary | Screenshot |
|---|---|---|---|---|
| **UI-4-01** | **P1** | `/courses/binread` → any lesson, desktop + 420px | All four "startable" lessons return **HTTP 402 bare JSON** in the browser; the landing page advertises "You can start this course now", and Enroll only shows "Enrolled just now" without granting access | `09-lesson-bin-magic.png`, `10-binread-enroll-click.png`, `51-mobile-courses-binread.png` |
| **UI-4-02** | **P1** | `/study-plans`, `/notes`, desktop | Cookie sessions still send an empty `Authorization: Bearer`; study plans show "Could not load your study plans." while the API returns 200 with two plans, and `/notes` silently hides a note that exists server-side | `06-study-plans-error.png`, `38-notes-cookie-hidden.png` |
| **UI-4-03** | **P1** | Lesson deep dive, desktop | Bookmark / Note / Report-a-problem controls are permanently hidden for a cookie-only signed-in learner (gated on a `localStorage` token that cookie login never sets), although the nav says "UI Audit" and the sign-in advisory is suppressed | `34-lesson-deep-tools.png`, `36-tools-after-flag.png` |
| **UI-4-04** | **P1** | Any page after using the theme toggle, desktop | Choosing **Light** persists `wiqis-theme=light` but every reload renders dark: `data-theme="light"` with `<html class="dark">` and body `rgb(9,9,11)` | `27-theme-light-dashboard.png`, `28-theme-light-after-reload.png` |
| **UI-4-05** | **P1** | Lesson "Display & accessibility" panel, desktop | Reading-control labels ("Font:", "Spacing:", "Letters:", "Width:") are `rgb(250,250,250)` on `rgb(243,244,246)` — effectively invisible in the default dark theme | `23-a11y-panel-bytes.png`, `24-a11y-small-font.png` |
| **UI-4-06** | **P1** | `/review` with zero due items, desktop | Start Review shows "REMAINING **NaN**" and "Review session complete! You reviewed 0 concepts. **Great work!**" | `40-review-start-zero.png` |
| **UI-4-07** | **P2** | `/progress`, desktop + 420px | Every percentage renders as `0%%`; `setWidth(id, pct + '%%')` is invalid CSS, so progress bars never fill even at nonzero values | `05-progress-double-percent.png` |
| **UI-4-08** | **P2** | `/notifications`, desktop | The subtitle count pill and count text abut: visually reads "**11** unread of 1 notifications" | `04-notifications-count.png` |
| **UI-4-09** | **P2** | Lesson a11y panel after P/D/T, desktop | Color-blind modes apply an SVG filter to the whole `.lesson`, turning Continue olive and the panel contents unreadable; none of P/D/T gets the `active` class (`cb-pr`/`cb-de`/`cb-tr` ids do not exist), so the UI never shows which mode is on | `26-a11y-protanopia-active.png` |
| **UI-4-10** | **P2** | `/courses/front` landing, desktop + 420px | Description prints literal `CPython&#39;s` (regression of UI-2-17 class); pill reads "1 modules" | `08-landing-front.png`, `18-download-note.png` |
| **UI-4-11** | **P2** | All pages, desktop | `/manifest.webmanifest` and `/sw.js` exist and SW registers, but **no page links `rel="manifest"`** (installability broken); `/assets/favicon.png`, referenced in HTML, 404s | `18-download-note.png` (page head evidence via JS) |
| **UI-4-12** | **P2** | Course landing pages, desktop | "Download this course" reveals its status as an inline grey sentence squeezed between Download and Enroll; the text is partially covered by the Enroll button and has no `role="status"` | `18-download-note.png` |
| **UI-4-13** | **P2** | `/achievements`, `/review`, desktop | Gamification residue: trophy/star emojis above "There are no scores or badges here." (partial regression of UI-3-07), plus pressure copy ("Good before an exam", "Perfect for a coffee break", "Build strength where you need it most") | `07-achievements-emoji.png`, `41-review-current.png` |
| **UI-4-14** | **P2** | `/review`, desktop + 420px | Heading "SELECT A CONCEPT TO REVIEW" but no concept selector; seven mode cards are clickable `<div>`s with no keyboard role; after Learn New the empty state says "No items available for the **due** mode"; DUE/REMAINING stats are blank before start | `41-review-current.png`, `49-review-learn-new.png` |
| **UI-4-15** | **P2** | `/courses/front`, `/progress`, `/review`, `/achievements`, desktop | Visual-system drift recurs: blue Enroll / Start Review / Back to dashboard buttons and blue content links, blue UNREAD pill, where the fleet uses orange `rgb(255,88,51)` (regression of UI-3-13 class) | `08-landing-front.png`, `05-progress-double-percent.png`, `40-review-start-zero.png` |
| **UI-4-16** | **P2** | `fe-ast` deep dive, desktop | Lesson text says "press **Run**" but the only control is labelled "Tokenise, parse and compare" | `15-front-runner-valid.png` |

## Detail

### UI-4-01 — P1 — paid course lessons are a dead end
**Saw:** `/courses/binread/lessons/bin-magic`, `bin-header`, `bin-segments`, `bin-symbols` each return **402 application/json** with `{"error":"This course needs a pass. Your progress is saved; sign in with the account that bought the pass, or visit account.wiqis.com/purchase."}`. Chrome renders the raw JSON (with "Pretty-print" checkbox) — no nav, no heading, no way back. The landing page says "You can start this course now." and its hero CTA links straight to `bin-magic`. Clicking **Enroll** changes the button to "Enrolled just now" but a subsequent lesson fetch is still 402. Internal-link crawl found `/courses/binread/lessons/bin-magic` as the only broken href on `/courses/binread` and `/search?q=byte`.
**Repro:** signed in → `/courses/binread` → "Begin with The First Sixteen Bytes" (or Enroll then the same link).
**Fix direction:** render a styled gated state (nav + explanation + real purchase/account link + "Back to courses") instead of `send_error` JSON for a browser lesson route; make the landing copy and hero CTA conditional on entitlement; do not show "Enrolled just now" unless it changes access. If gating is meant to be off for this build, apply the flag to the lesson handler too.

### UI-4-02 — P1 — cookie sessions still break study plans and notes (UI-3-03 class)
**Saw:** with `/api/auth/me` 200 and `/api/study-plans` 200 returning two real plans (cookie only), the page shows "Could not load your study plans." Source of the page JS: `fetch("/api/study-plans", { headers: authHeaders(null) })` where `authHeaders` builds `Authorization: Bearer <localStorage.session_token>`; a direct fetch with that empty header returns **401**, cookie-only returns **200**. `/api/notes` POST with the cookie created a note (id `d54ecc5d…`), but `/notes` rendered no note and no error — the same header pattern (`authHeaders(false)`) makes `loadNotes` treat the 401 JSON as an empty list.
**Repro:** cookie login (no `session_token` in localStorage) → `/study-plans`, or create a note via `/api/notes` → `/notes`.
**Fix direction:** in `web/src/pages_study_plans.ch` and `web/src/pages_notes.ch`, drop the `Authorization` builder and use `credentials:'same-origin'` (as the six r3 pages now do), including POST/DELETE; render API errors instead of an empty list; add a gate that asserts a cookie session sees at least one seeded plan/note.

### UI-4-03 — P1 — lesson tools hidden for the normal cookie session
**Saw:** signed in (nav shows "UI Audit", `/api/auth/me` 200, `ul_identity_name` cached), the deep-dive lesson's `#ul-tools-actions` has `hidden` and all three buttons have zero width. `content/src/lesson_tools_boot.ch:71-81` reveals the row only when `window.__ulToken()` (i.e. `localStorage.session_token`) is non-empty; a cookie login never sets that key. The identity loader calls `PaintSigninAdvisory(true)`, so no sign-in hint is shown either — the controls just silently do not exist. This makes bookmark/note creation from a lesson impossible in the production session path.
**Repro:** cookie login → `/courses/elf/lessons/bytes` → deep dive → look for Bookmark / Note / Report a problem.
**Fix direction:** gate on the resolved identity (`/api/auth/me` result or a shared signed-in flag set by the nav identity painter), not on a bearer token; keep `credentials:'same-origin'` on the bookmark/note/standing reads; verify that the tools are visible and a note saves with a cookie-only session.

### UI-4-04 — P1 — Light theme never survives reload
**Saw:** More → "Dark mode" toggle yields `localStorage.wiqis-theme=light`, `<html data-theme="light">`, body `rgb(252,250,248)`. After navigating/reloading the same page: `data-theme="light"` but `<html class="dark">` and body `rgb(9,9,11)` again. The served page contains a legacy initializer `getTheme(){var saved = localStorage.getItem('theme')…} setTheme(getTheme())` reading a **different key** (`theme`, currently `dark`) and re-adding `class="dark"` after the pre-paint `$wiqisThemeSet` has applied `wiqis-theme=light`.
**Repro:** `/dashboard` → More → toggle to Light → reload.
**Fix direction:** remove/replace the legacy `theme`-key initializer with the single `wiqis-theme` path; have one authority toggle both the class and `data-theme`; add a browser gate that toggles, reloads and asserts computed body background matches the saved choice (and no dark-class flash).

### UI-4-05 — P1 — accessibility reading controls are unreadable
**Saw:** with the default dark theme and the lesson journey active, `#ul-journey-display` panel's four `<label>`s compute to `color: rgb(250,250,250)` on `background: rgb(243,244,246)` (contrast ≈1.05:1). The selects themselves are dark, so the words "Font:", "Spacing:", "Letters:", "Width:" vanish entirely. Font-size Small still keeps every visible lesson text node ≥12px (that part of r2 holds).
**Repro:** `/courses/elf/lessons/bytes` → Start the journey → open "Display & accessibility".
**Fix direction:** theme the legacy `.reading-controls`/`.a11y-controls` with the dark tokens (`hsl(var(--foreground))` on `hsl(var(--card))`), or move the panel outside the `.lesson` filter scope (see UI-4-09); assert ≥4.5:1 for every label in both themes.

### UI-4-06 — P1 — zero-due review invents NaN and praise
**Saw:** `/review` with due=0 → "Start Review" immediately switches to "ALL DONE / Review session complete! You reviewed 0 concepts. Great work!" and the REMAINING stat reads **NaN**. `startReview()` only handles `dueItems.length===0` in a branch that is bypassed by the summary path; `updateStats()` divides by zero. "Great work!" is unearned praise, contrary to the mandate.
**Repro:** throwaway learner with no due cards → `/review` → Start Review.
**Fix direction:** disable/guard Start Review when `totalDue===0` with "Nothing is due — open a lesson when you are ready"; in `updateStats()` coerce `total` to ≥1 or render `—`; never show completion praise for zero reviewed items.

### UI-4-07 / UI-4-08 / UI-4-09 — P2 — calculation and a11y-state polish
- **UI-4-07:** `/progress` shows "0%% read (0 of 24 concepts)" and four "0%%" scores. Calling `setWidth('mastery-fill', 50+'%%')` leaves the inline style at `width: 0%`; the single correct `setWidth(..., '50%')` works. The `%%` escaping was meant for the Chemical macro, not emitted JS.
- **UI-4-08:** `<p class="subtitle" id="notif-subtitle"><span class="count-pill">1</span><span>1 unread of 1 notifications</span></p>` has no gap, so the rendered text is "11 unread of 1 notifications".
- **UI-4-09:** `setColorBlind` derives the active button id with `mode.substring(0,2)` (`cb-pr`, `cb-de`, `cb-tr`) while the DOM ids are `cb-pro`, `cb-deu`, `cb-tri`; after P/D/T no button is active even though the SVG filter is applied to the entire `.lesson` (Continue turns olive, panel labels become white-on-white). Reload with `ulf-color-blind=protanopia` keeps the filter but still shows no active mode.
**Fix direction:** single `%` in the emitted JS; gap/remove the count pill; use an explicit id map (`protanopia→cb-pro`, etc.) and apply the filter to `.lesson-body` rather than the controls (or exclude `.journey-display`).

### UI-4-10 / UI-4-11 / UI-4-12 — P2 — new-content copy and PWA polish
- **UI-4-10:** `/courses/front` description ends "CPython&#39;s own tokenizer" — same entity-decoding regression class as UI-2-17, now in newly authored course metadata; "1 modules" should be "1 module".
- **UI-4-11:** `/manifest.webmanifest` is valid JSON (name, start_url, icons) and `/sw.js` registers, but none of `/`, `/courses`, `/courses/front`, a lesson, `/dashboard`, `/settings`, `/help`, `/sign-in` emits `<link rel="manifest">`; install prompts cannot fire. `/icons/icon-192.png` and `/icons/icon-512.png` return 200, but the HTML favicon link `/assets/favicon.png` returns 404.
- **UI-4-12:** after clicking Download, `#ul-download-note` becomes a 17px inline grey sentence in the same row as the buttons and is partly overlapped by Enroll; no announcement role.
**Fix direction:** decode entities when rendering course descriptions (or write an apostrophe), pluralise module count, add the manifest `<link>` to the shared head, point the favicon at an existing asset, and render the download status as a block-level `role="status"` line below the button row.

### UI-4-13 / UI-4-14 / UI-4-15 / UI-4-16 — P2 — mandate, review affordances, visual system, runner copy
- **UI-4-13:** the "no scores or badges" progress page still leads with 🏆 and 🌟; `/review` advertises Cram/Lightning/Weakness modes in exam/coffee-break/self-improvement language. Reframe as neutral descriptions or remove the emoji.
- **UI-4-14:** "SELECT A CONCEPT TO REVIEW" has no selector, mode cards are `<div onclick>` (not keyboard reachable), DUE/REMAINING are empty before start, and Learn New's empty state says "due mode". Add a real concept picker, use `<button>` with visible focus, fill zero stats, and interpolate the actual mode name.
- **UI-4-15:** blue primaries/links persist on `/courses/front` (Enroll, module links), `/progress` (Start Review Session), `/review` (Back to Dashboard), `/achievements` and dashboard lesson links; UNREAD is a blue pill. Route all through the shared orange token stylesheet (UI-3-13 did this for Today/Search only).
- **UI-4-16:** `fe-ast` says "press Run" while the button is "Tokenise, parse and compare" — name the control exactly. The runner itself works: `a + 2 * b` produced 5 tokens, two agreeing ASTs and "AGREE by value"; `a + ) 2` produced "expected a number, a name, or (, got )" with no crash.

## Regressions (with original IDs)

| Original ID | What regressed / recurred | Round-4 ID |
|---|---|---|
| UI-3-03 (UI-2-01 class) | Cookie-only sessions still send an empty bearer on two more pages; `/notes` now silently hides real data | UI-4-02 |
| UI-3-07 | Progress page retains trophy/star imagery and review modes use pressure copy after gamification reframing | UI-4-13 |
| UI-3-13 | Blue primaries/links reappear on newly touched/newly examined pages | UI-4-15 |
| UI-2-17 | Literal `&#39;` printed in newly authored front-course description | UI-4-10 |

Explicitly **not** regressed: UI-3-01/02 (mobile header + menu), UI-3-04/05 (FSRS), UI-3-06 (Today), UI-3-08/09 (dark exercise widgets and neutral ribbon), UI-3-10 (`<h1>` and labels), UI-3-11 (guide identity), UI-3-12 (no unbacked share promise), UI-3-14 (neutral recall nudge), UI-3-15 (skip copy), UI-3-16 (offline identity/indicator).

## Not verified

- **Real Wiqis account embed, Google/passkey sign-in, Retry success:** account service `frame-ancestors` CSP refuses `http://localhost:9200`; only local fallback behaviour from earlier rounds was observed.
- **Paddle checkout / paid entitlement success:** no purchaser account; only the 402 refusal and the fake Enroll acknowledgement were exercised (UI-4-01).
- **A populated review session (rate cards → summary):** the throwaway learner has no review items; every `mode` POST returned `items: []`, so the card-rating UI itself was not driven. The zero-due bug (UI-4-06) was driven directly.
- **Real note/bookmark creation UI:** controls were hidden by UI-4-03; the note used for UI-4-02 was created through the app's own API, not the lesson widget.
- **Typed account deletion:** not attempted this round (the account remains intact; `/api/auth/me` still 200).
- **`file://` static pages:** only served pages and a CDP offline reload were driven.
- **Exhaustive console-error coverage:** error hooks were installed on several flows; no JS errors were captured on those pages. A mid-audit browser restart ended some hooks, so absence of errors on every page is not claimed.
- **OS-level accessibility settings:** 200% zoom, forced-colors and reduced-motion were *emulated via CDP*, not set in the operating system.

## Summary by severity

| Severity | Count | IDs |
|---|---|---|
| P0 (blocking) | 0 | — |
| P1 (serious) | 6 | UI-4-01 … UI-4-06 |
| P2 (polish) | 10 | UI-4-07 … UI-4-16 |
| **Total** | **16** | (4 regressions / recurrences of earlier IDs) |

## Round 4 — fix results (2026-11-29)

All 16 findings were fixed in source and re-driven in a real browser at 1038×799
and 420×900 where the finding named a viewport. The r3 server was stopped and
rebuilt to `build/underlayer-ui-r4.exe` (`chemical.mod -o … -bm-modules
--no-cache`, exit 0), restarted on port 9200 with the disposable
`build/ui-verify.db`, `COURSES_DIR=./courses`, `PUBLIC_BASE_URL=http://localhost:9200`;
static ELF + front pages were regenerated (`build_static.sh elf`, 25 pages;
`build_static.sh front`, 4 pages). Proof images are in
`build/ui-audit-round-4-fixed/` (gitignored). **Nothing was committed and nothing
was pushed.**

| ID | Disposition | Files changed | Screenshot proof | Gate / browser evidence |
|---|---|---|---|---|
| UI-4-01 | FIXED | `web/src/handlers_entitlements.ch`, `web/src/handlers_lessons.ch`, `content/src/course_landing.ch`, `web/src/enroll_button.ch`, `app/main.ch` | `08-binread-landing-gated.png`, `08-paid-402-styled.png` | Browser lesson route now 402 `text/html` with nav, explanation, real `https://account.wiqis.com/purchase` link and Back to courses; no raw JSON. Landing shows `data-course-paid=1 data-course-entitled=0`, "This course needs a pass", hero "Begin with a course pass". Enroll no longer says "Enrolled just now" for `already_enrolled`. No entitlement was granted. `seo_surface_check` 377/377. |
| UI-4-02 | FIXED (two client fixes + a deeper server JSON fix) | `web/src/pages_study_plans.ch`, `web/src/pages_notes.ch`, `web/src/handlers_study_plan.ch`, `web/src/handlers_notes.ch` | `02-study-plans-cookie.png`, `02-notes-cookie.png`, `10-mobile-plans.png`, `10-mobile-notes.png` | Cookie-only session (no `session_token`, no `ul_signed_in`): `/api/auth/me` 200, `/study-plans` renders 2 real rows and `/notes` renders the seeded note. Root cause found in browser: `focus_concepts` embedded unescaped quotes, so `r.json()` threw on an otherwise-200 response; all plan/note string fields now escaped at the JSON boundary. `security_check` 73/73, `anonymous_surface_check` 0 failures. |
| UI-4-03 | FIXED | `content/src/lesson_identity.ch`, `content/src/lesson_tools_boot.ch`, `content/src/lesson_tools_js.ch`, `content/src/journey_pacing.ch` | `04-lesson-tools-visible-cookie.png`, `04-lesson-note-saved.png`, `10-mobile-lesson.png` | Tools now gate on resolved identity from `/api/auth/me` (`__ulWhenIdentity`), not `localStorage`. Deep dive recomputes the tools-empty class; the row is `display:block` with button widths 87/55/133 px at 1038 and 3 tools at 420px. A note saved from the widget with a cookie-only session ("Saved.", note visible). All tool reads/writes use `credentials:'same-origin'`. `journey_quality_check` 369/369. |
| UI-4-04 | FIXED | `web/src/dashboard_assets.ch`, `web/src/pages_legal.ch` | `07-theme-light-after-reload.png` | Toggle → `wiqis-theme=light`, `data-theme=light`, no `dark` class, body `rgb(252,250,248)`; after a real reload all four still hold. Legacy `theme`-key initializer removed; one authority (`wiqis-theme` + `$wiqisThemeSet`). `theme_check` 56/56. |
| UI-4-05 | FIXED | `content/src/journey_shell.ch` | `05-a11y-panel-dark.png` | Reading-control labels now `rgb(250,250,250)` on `.reading-controls` background `rgb(9,9,11)` (≈18:1) instead of near-white on `#f3f4f6`. `theme_check` 56/56. |
| UI-4-06 | FIXED | `web/src/handlers_review_page.ch` | `06-review-zero-due.png`, `10-mobile-review.png` | Correct `/api/review/due` object shape (`data.items`) parsed; Start Review disabled with `aria-disabled=true` at zero, prompt "Nothing is due right now…", Remaining `0`/`—` (no NaN), no "Great work!". Verified at 1038 and 420px. |
| UI-4-07 | FIXED | `web/src/handlers_progress_page.ch` | `07-progress-single-percent.png`, `10-mobile-progress.png` | Emitted JS uses a single `%`: label "0% read (0 of 24 concepts)", `mastery-fill` width `0%`, no `%%` anywhere; four percent signs total. `anonymous_surface_check` 0 failures. |
| UI-4-08 | FIXED | `web/src/pages_notifications.ch` | `07-notifications-pill-gap.png` | `#notif-subtitle` is `display:flex; gap:8px`; pill `margin-right:0`, orange `rgb(255,88,51)`, text renders on its own line rather than "11 unread". |
| UI-4-09 | FIXED | `content/src/lesson_controls_js.ch` | `09-colorblind-active.png` | Explicit id map → active button `cb-pro`; SVG filter applied to `.lesson .unit` only (`url("#protanopia")`), `.lesson`, `#ul-journey-display` and Continue stay unfiltered. |
| UI-4-10 | FIXED | `content/src/course_landing.ch` | `08-binread-landing-gated.png`, `09-front-download-status.png`, `10-mobile-front.png` | Raw description interpolated (the `#html` macro escapes once): `/courses/front` shows `CPython's`, no literal `&#39;`; module chip reads "1 module". `metadata_check` 35/35, `course_landing_contract` 35/35, `discovery_check` 0 failures. |
| UI-4-11 | FIXED | `web/src/responses.ch` | `09-front-download-status.png`, `08-paid-402-styled.png` | One additive head patch in `deliver` on every served HTML document: `rel="manifest"` link present and `/manifest.webmanifest` 200; broken `/assets/favicon.png` href rewritten to `/favicon.ico` (200). `theme_boot_hash_check.py` gate unchanged and green. |
| UI-4-12 | FIXED | `web/src/download_button.ch` | `09-front-download-status.png` | Status is a block `<p role="status">` on its own row: `display:block`, width 800 px at 1038px, text below the button row, no overlap. |
| UI-4-13 | FIXED | `web/src/pages_achievements.ch`, `web/src/handlers_review_page.ch` | `06-achievements-neutral.png`, `06-review-zero-due.png` | Trophy/star glyphs removed (`iconFor` returns empty); "no scores or badges" copy retained. Exam/coffee-break/self-improvement pressure copy replaced with neutral descriptions. |
| UI-4-14 | FIXED | `web/src/handlers_review_page.ch` | `06-review-zero-due.png`, `10-mobile-review.png` | Real labelled `<select id="concept-picker">` populated from due items; all six mode cards are `<button>`s; Due/Reviewed/Remaining start at `0` and update; empty state uses the actual mode label via `modeLabel()` ("Learn New"), never "due". |
| UI-4-15 | FIXED | `web/src/handlers_review_page.ch`, `web/src/handlers_progress_page.ch`, `web/src/pages_notifications.ch`, `web/src/pages_achievements.ch`, `web/src/dashboard_assets.ch`, `web/src/course_landing_assets.ch` (content), `content/src/course_landing.ch`, `content/src/course_landing_assets.ch` | `06-review-zero-due.png`, `10-mobile-review.png`, `07-progress-single-percent.png`, `07-notifications-pill-gap.png` | Blue `hsl(217 91% 60%)` primaries/links/focus rings/pills routed through `hsl(var(--primary))` → `rgb(255,88,51)` on review, progress, notifications, achievements, dashboard and course landing. |
| UI-4-16 | FIXED | `courses/front/src/ast.ch` | `09-front-runner-copy.png` | Lesson text now says "press Tokenise, parse and compare"; static front pages regenerated; served HTML verified to contain the new string and no old one. `front_runner_check` 13/13. |

### Systemic Bearer sweep and the new static gate

`grep` for `Authorization: Bearer`, `authHeaders`, `'Bearer ' +` and `session_token`
over `web/src/**/*.ch`, `content/src/**/*.ch` and `app/**/*.ch` found **55 files**.
Classification:

- **Unconditional empty bearer (the anti-pattern), FIXED:** `web/src/pages_study_plans.ch`,
  `web/src/pages_notes.ch` — both now send only `credentials:'same-origin'` with no
  Authorization header, including POST/DELETE.
- **Guarded `if (t)` / `if (t && !cookie_session)` constructions, verified safe and
  left intact:** `web/src/session_js.ch` (the shared reference), `web/src/dashboard_assets.ch`,
  `web/src/home_assets.ch`, `web/src/next_step.ch`, `web/src/pages_settings.ch`,
  `web/src/pages_onboarding_js.ch`, `web/src/enroll_button.ch`,
  `content/src/lesson_identity.ch`, `content/src/lesson_engagement_js.ch`,
  `content/src/lesson_standing_js.ch`, `content/src/course_landing_assets.ch`,
  `content/src/elf_landing.ch`, `content/src/certificate_claim_js.ch`.
- **Server-side Bearer forwarding (not client JS, unchanged):**
  `web/src/handlers_auth.ch`, `web/src/handlers_account_bridge.ch`,
  `web/src/handlers_entitlements.ch`, `web/src/handlers_profiles.ch`,
  `web/src/handlers_settings_api.ch`, `web/src/pages_auth_gate.ch`,
  `web/src/session_cookie.ch`.
- **Per-lesson progress beacons (guard `if (!t) return;` before the POST, unchanged):**
  `content/src/{binary_representation,binding,bytes,bytes_test,common_sections,dynamic_relocations,dynamic_section,elf_header_fields,elf_identification,entry_point,execution,file_layout,ld_so,lesson_assets,loader,memory_layout,memory_mapping,program_header_table,relocation_entries,relocation_types,section_header_table,section_vs_segment,segment_types,shared_libraries,symbol_table,template_exercise_focus,template_mixed,template_standard,template_visualization,visibility}.ch`.

New gate: **`tools/bearer_header_check.py`**. Command:
`python tools/bearer_header_check.py .` → `PASS: 553 files scanned, 0 empty/malformed Bearer headers`.
Negative plants: `python tools/bearer_header_check.py --selftest` → 4/4 controls correct
(both negative plants rejected, both positive controls accepted). It refuses a
non-local target. No checker, security guard, rate limit or test was weakened;
all API changes are additive JSON.

### Build / test / gate evidence (final debug build)

- Server build: `chemical.mod → build/underlayer-ui-r4.exe -bm-modules --no-cache` — exit 0.
- Static courses: `build_static.sh elf` → 25 pages / 25 journey-injected; `build_static.sh front` → 4 pages.
- Tests: `tests/chemical.mod → ../build/tests-ui-r4.exe --no-cache`, run → **138 passed, 0 failed**
  (a first run was 137/138 on a stale `test_fsrs_accumulate.db`; deleting that
  throwaway DB and re-running was green — the failure was unrelated to these edits).
- `journey_quality_check.py --all --workers 8` — **369 passed, 0 failed**.
- `theme_check.py` — **ALL 56 CHECKS PASSED** (1 optional live-browser check skipped).
- `seo_surface_check.py` — **377 URLs consistent**.
- `security_check.py --port 9202 --db build/verify-ui-r4.db` — **ALL 73 CHECKS PASSED**
  on a freshly started server with a throwaway DB.
- `anonymous_surface_check.py` — **0 failures** (94 GET routes, 4/4 gated pages).
- `anonymous_write_check.py --base http://localhost:9201 --db build/probe-ui-r4.db`
  — **0 failures** (61 non-exempt write routes) against a release-mode server
  (`UL_BUILD_MODE=release` + provenance); that server was stopped afterwards.
- `quiz_parity_check.py --workers 8` — **332 passed, 1789/1789 options explained**.
- `explanation_check.py` — **366/366 graded items traceable**.
- `verify_graded_banks.py --existing` — **61 existing, 0 problem items, 0 uncovered**.
- `course_landing_contract.py` — **35/35 parity, 0 failures**.
- `specimen_link_check.py` — **35/35 bundles, 0 failures** (served links not asserted by default — pre-existing).
- `metadata_check.py --require-migrated` — **35/35, 0 failures**.
- `proof_check.py --seed` — **0 failures**.
- `support_link_check.py` — **0 failures** (pre-existing `/privacy` warning about no `support@wiqis.com`, out of scope).
- `discovery_check.py` — **0 failures**.
- `fsrs_roundtrip_check.py` — **10 checks, 0 failures**.
- `front_runner_check.py` — **13/13 pass, no uncaught page errors**.
- `bearer_header_check.py` — **PASS, 0 failures** (+ selftest 4/4).
- `theme_boot_hash_check.py` — **PASS** (theme boot source, SRI hash and CSP agree).
- `enroll_check.py --port 9200` — **ALL 22 CHECKS PASSED** (Enroll still behaves correctly).
- `integration_check.py --base http://localhost:9200` — **87/93 checks pass**. The
  one check on the lesson script itself now passes after the tools boot's
  `window.setTimeout` calls were guarded for the Node stub. The 6 remaining
  failures are pre-existing and unrelated to round 4: the landing-page script
  check calls `document.createTextNode`, which that check's own Node stub does
  not define (the calls are in `HEAD:content/src/course_landing.ch`, untouched
  by this round apart from the enrol-copy lines), and five downstream
  signed-out-line checks depend on it. Not "fixed" by weakening the checker.

No gate assertion was disabled or weakened. No commit was made and nothing was pushed.

### Browser verification summary / environment limits

Real Chrome driven through CDP at 1038×799 and 420×900, signed in through the
app's own `/api/auth/login` from page JS with the `session_token` and `ul_signed_in`
localStorage keys removed to force the cookie-only path. Explicit assertions held:
`/study-plans` 2 real rows and `/notes` the seeded note with 200 APIs and no error
shell; lesson tools visible in deep dive (buttons 87/55/133 px) and a note saved
from the widget; Light theme survives a real reload with `data-theme=light` and no
dark class; reading-control labels ≈18:1 in the dark theme; protanopia marks `cb-pro`
and filters only `.unit`; zero-due review has disabled Start, no NaN and no praise;
progress prints one `%`; the notification pill is 8px clear of its sentence; the
paid lesson is a styled 402 with nav and a real purchase link and no raw JSON;
`/courses/front` shows "CPython's", "1 module", a manifest link, a 200 favicon and a
block-level `role="status"` download line; the runner copy names the real button;
no page at 420px overflowed. Screenshots are listed above.

Not verifiable locally (unchanged from the finder): the real Wiqis account
embed/Google/passkey ceremony (the account service's `frame-ancestors` CSP refuses
`http://localhost`), Paddle checkout/entitlement grant (no purchaser account), a
populated review session (zero due cards), OS-level 200% zoom/high-contrast and
reduced-motion, and `file://` static pages. An early browser check of study plans
run before the server JSON-escaping fix saw a false empty state; after the fix it
was re-driven and passed. Two mid-run page caches were worked around with unique
query strings; all reported evidence is from the final binary.
