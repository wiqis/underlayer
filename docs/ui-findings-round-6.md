# Underlayer UI findings — round 6 (FINDER pass, untested flows + post-fix coherence)

**Date:** 2026-11-30
**Build:** server already running at `http://localhost:9200/`, repo HEAD `789f921` (r5 binary, regenerated static pages). I did not kill, rebuild or redeploy the server. Work tree was clean at start; the only tracked file I added is this report. Screenshots are in `build/ui-audit-round-6/` (gitignored).
**Standards applied:** `docs/learner-first-mandate.md`, `docs/ui-ux-design.md`.
**Constraint:** no source edits, no commit, no push.

## How I tested

- **Accounts:** registered three fresh throwaway learners through the app's own `/api/auth/register` from browser JS (`ui-audit-r6@test.dev`, `ui-audit-r6b@test.dev`, `ui-audit-r6c@test.dev`, `ui-audit-r6d@test.dev`, all `AuditPass123!`) and reused the three round-5 throwaways. Signed in via `/api/auth/login` (HttpOnly cookie; the real account embed is CSP-blocked on localhost). One certificate row was seeded directly in the disposable `build/ui-verify.db` because no account had earned one — the page itself and its API were then driven from the browser. The deactivated account was reactivated and is intact; no typed account deletion was performed.
- **r5 fix re-drive:** cookie learner's read beacon records `/api/progress.concepts_started` and shows "Read" (no "Sign in to record your progress"); review card shows a real question, an answer reveal, rating-specific feedback and `aria-live`, and the summary appears; due counts agree at 0 across `/api/review/due`, dashboard, `/progress`, course landing and `/review`; a planner session appears on `/today`; rebuilding Today resets the completion state; onboarding with advanced choices and 6 diagnostic answers ends on "Your starting lesson / Program Header Table — continues from Entry Point" with that concept's own title and description; rank/TOC contrast and note-delete announcement hold. Regressions/new gaps are listed below.
- **New flows:** certificate issue/claim/list/page/API (including an anonymous verification fetch), notification mark-all-read and empty-state source, Settings → Your data (JSON export, wrong deactivation phrase, deactivate → reactivate → login again, wrong delete phrase), `/forgot-password` and `/reset-password` (empty, mismatched, invalid token) with `window.alert` stubbed to capture modal messages, PWA manifest/SW/offline reload of a lesson and `/courses`, a 20-Tab keyboard pass over ten pages, computed WCAG contrast of every visible leaf text node on ten pages in both themes, a copy scan of 35 URLs, and the `front` runner (valid + broken input), `binread` paywall, and mobile-overflow sweep of 37 URLs at 420px.
- **Viewports:** 1038×799, 768×900 and 420×900; contrast in both themes via `localStorage.wiqis-theme` + real reload. Overflow measured as `document.documentElement.scrollWidth` vs `innerWidth` and by per-element `getBoundingClientRect().right`.
- **Techniques:** AX tree + box models via CDP, computed styles/colors, real and programmatic clicks, `fetch` probes of the app's own APIs, `window.onerror`/stubbed `alert`, `DOMParser`-style DOM crawls, and one screenshot per finding.

## Findings — severity sorted

| ID | Sev | Page + viewport | Summary | Screenshot |
|---|---|---|---|---|
| **UI-6-01** | **P1** | `/dashboard`, lesson, all viewports — a signed-in learner with an empty display name | A cookie-authenticated learner is rendered as **anonymous**: nav shows "Sign in" with no Sign out, and the lesson's Bookmark / Note / Report-a-problem controls are hidden (0px). Identity is gated on a non-empty `display_name || username || name`, and `/api/auth/register` ignores the `display_name` field, so registering without `name` produces exactly this state | `s3b-dashboard-empty-name-signin.png`, `s3c-lesson-blank-name-tools-hidden.png` |
| **UI-6-02** | **P1** | Ten pages, Light theme, all viewports | Systemic contrast failure: brand orange `rgb(255,88,51)` is used as **text** on white/off-white surfaces at **3.14:1 / 3.01:1** (AA needs 4.5:1) — **163 failing leaf text nodes** on `/progress`, `/courses`, `/dashboard`, `/courses/elf`, lesson, `/review`, `/settings`, `/today`, `/notes`, `/certificates`; amber stats are 2.13:1 and muted metadata 4.4:1 | `s9c-progress-light.png`, `s9c-courses-light.png`, `s9c-dashboard-light.png` |
| **UI-6-03** | **P2** | `/certificates/:id`, desktop + mobile | Certificate page prints a hardcoded **"Verify at: localhost:9000/certificates/…"** (wrong host/port for the served app), points at the certificate itself rather than a verification affordance, and has **no nav, no Back link, no Print/Save control** — nothing about it supports trust | `s4b-cert-page.png`, `s4b-cert-mobile.png` |
| **UI-6-04** | **P2** | `/certificates/:id`, 420px | Document overflows horizontally: `scrollWidth 484` vs `innerWidth 420`; the unwrapped `Verify at:`/certificate-ID line has `scrollWidth 397` in a `clientWidth 230` box | `s4d-cert-420.png`, `s4c-cert-overflow-420.png` |
| **UI-6-05** | **P2** | `/forgot-password`, `/reset-password`, desktop | Every validation/error path uses a blocking native `alert()` ("Passwords do not match.", "Invalid or missing reset token.", `data.error`) with **no inline `role="alert"`/`role="status"` region**; `/reset-password` with no token renders a fully usable-looking form and only complains after submit | `s7d-forgot-alert.png`, `s7c-reset-alert.png` |
| **UI-6-06** | **P2** | `/dashboard`, 420px | Closed dashboard overflows by 6px (`scrollWidth 426` vs `420`): four progress-row nodes (`.my-nums`, `.my-pct`, `.my-track`, `.my-fill`) end at x=426 — recurrence of UI-2-03's mobile-overflow class | `s14c-dashboard-420.png` |
| **UI-6-07** | **P2** | Eight pages, both themes | The "Skip to content" link is still white on the brand orange (`rgb(255,255,255)` on `rgb(255,88,51)` = **3.14:1** at 16px) — a selector the UI-5-12 foreground sweep missed | `s9c-dashboard-light.png` |
| **UI-6-08** | **P2** | `/today` ← `/study-plans`, desktop | "Build my day" **silently drops the planner session**: after a 25-min session is shown on Today, rebuilding replaces it with a generated 15-min item; the 25-min row still exists in `/api/study-plans` but is no longer displayed. Before rebuild the page says "About 15 minutes" next to the 25-min item | `s14-today-plan.png`, `s18-today-rebuilt.png` |
| **UI-6-09** | **P2** | `/settings` → Your data, desktop | After a successful deactivation the page says "Account deactivated. You have been signed out." and `/api/auth/me` is 401, but the nav still renders "Round Six / Sign out" with `__ulIdentitySignedIn = true` | `s6f-data-deactivated.png` |
| **UI-6-10** | **P2** | `/review` summary, `/notifications`, desktop | Pluralisation defects in status copy: "Session finished. You reviewed **1 concepts**." and "**1 notifications**, none unread" | `s2c-review-summary.png`, `s5-notifications-after.png` |
| **UI-6-11** | **P2** | All pages (head), desktop | PWA polish: the served favicon is an empty `data:,` link and no `<meta name="theme-color">` is emitted, although the manifest declares `#112241` — install icons/theme-color are not reflected in the tab/UI | `s8-pwa-head.png` |

## Detail

### UI-6-01 — P1 — an authenticated learner with no display name is treated as anonymous
**Saw:** registered `ui-audit-r6b@test.dev` with only email/password. `/api/auth/me` returns 200 and `{"name":"","username":"","display_name":""}` (the register handler reads `name`, not `display_name`, and stores it as display name). On `/dashboard` the nav slot reads "Sign in" with no Sign out and `__ulIdentitySignedIn === false`; on `courses/elf/lessons/bytes` `#ul-tools-actions` is `hidden`, all three tool buttons are 0px, and the sign-in advisory is visible. Progress recording still works (pill "Read"), so the failure is purely the identity gate. Setting a display name via `PUT /api/user/profile` immediately produces "Round Six / Sign out" and enables the tools.
**Repro:** `POST /api/auth/register` with no `name` → visit `/dashboard` and any lesson → compare with `/api/auth/me`.
**Fix direction:** resolve "signed in" from the session result/cookie (`__ulIdentityResolved` + a 200 `/api/auth/me`), not from a non-empty name; fall back to the email local part or a neutral "Account" chip. Apply the same resolved flag in `__ulPaintIdentity` and `__ulBootTools`. Separately, accept `display_name` in `handle_register` or document that only `name` is stored. This is the UI-4-03 / UI-5-01 identity-gate anti-pattern on the default new-learner state.

### UI-6-02 — P1 — Light-theme text fails WCAG AA across the fleet
**Saw:** computed contrast of every visible leaf text node on ten pages, both themes. Dark theme is almost clean (only the skip-link, UI-6-07). Light theme has 163 failing nodes: `rgb(255,88,51)` on white = 3.14:1 and on `rgb(252,250,248)` = 3.01:1 for nav links, active tabs, course titles, support links, `.ns-go`, `.concept-link`, `.today-item-link`, `.journey-energy-btn`, `.journey-start-eyebrow`; `rgb(245,159,10)` stats = 2.13:1 (large text needs 3:1); `rgb(113,113,122)` metadata on `rgb(244,244,245)` = 4.4:1.
**Repro:** set `wiqis-theme=light`, reload `/progress` or `/courses`, measure computed `color`/background.
**Fix direction:** add a distinct darker "brand text on light" token (e.g. `hsl(14 90% 38%)` ≈ 4.6:1 on white) for links/labels/active states, leaving the brand orange for fills only; darken amber numerals; raise muted foreground slightly. Add a computed-contrast assertion to `theme_check.py` covering Light as well as Dark (the r5 assertion covered foreground-on-brand-orange buttons but not orange-as-text).

### UI-6-03 — P2 — certificate page is not a trustworthy verification artifact
**Saw:** a seeded certificate opens at `/certificates/ui6cert…` with a clean card ("This is to certify that / Round Six / has successfully completed the course / Executable and Linkable Format / Completed on 2026-11-30"), but the footer says **"Verify at: localhost:9000/certificates/ui6cert…"** — the app is served on port 9200, there is no scheme, and the URL is the certificate page itself. `document.querySelectorAll('a')` and `button` are both empty: no nav, no Back to certificates, no Print/Save as PDF, no issuer/signature explanation. `GET /api/certificates/:id` does return the full record anonymously (200), so a real verification affordance is possible but is neither named nor linked.
**Repro:** seed/earn a certificate → open `/certificates/<id>` → read the footer and look for any control.
**Fix direction:** derive the verify URL from the configured public base URL and point it at a documented verification route; add a shared nav plus "Back to certificates" and a print stylesheet/Print control; state who issued and how to verify. Remove the literal `localhost:9000` from `web/src/handlers_certificates.ch:212`.

### UI-6-04 — P2 — certificate page overflows at 420px
**Saw:** at 420×900 the certificate page has `document.documentElement.scrollWidth = 484`, `body.scrollWidth = 476`; `.cert-verify` has `scrollWidth 397` inside `clientWidth 230`, and `.cert-inner` `scrollWidth 437` vs `clientWidth 310`. The long monospace ID/verify line drives the overflow; no element's box extends past the viewport, so a box-only check misses it.
**Repro:** open any `/certificates/<id>` at 420px and compare `scrollWidth`/`innerWidth`.
**Fix direction:** `overflow-wrap:anywhere` / `word-break:break-word` on `.cert-id` and `.cert-verify`, and reduce `.cert-inner` padding below 640px.

### UI-6-05 — P2 — auth forms still use modal `alert()` for all feedback
**Saw:** stubbing `window.alert` and submitting `/reset-password?token=invalid` captured "Passwords do not match."; submitting `/reset-password` with a valid-looking password pair but no token captured "Invalid or missing reset token."; `/forgot-password` has a `.catch(function(){alert('Network error. Please try again.')})`. The pages contain no `role="alert"`/`role="status"` nodes, so the messages are modal, vanish on dismiss and are not announced by assistive tech. Source: `web/src/pages_auth.ch:88,187,188,195,201`.
**Repro:** open either page → submit mismatched passwords / no token → observe a browser dialog instead of inline copy.
**Fix direction:** reuse the Settings inline pattern (`<p role="alert">` / `role="status">`, hidden until set); validate the token before showing the form or render an explicit "This reset link is invalid or has expired" state; map API errors to inline text.

### UI-6-06 — P2 — dashboard mobile overflow (recurrence of UI-2-03)
**Saw:** at 420px, closed `/dashboard` reports `scrollWidth 426` with `innerWidth 420`. Four nodes end at x=426: `.my-nums`, `.my-pct`, `.my-track`, `.my-fill` (each 90px wide, starting at x=336). This is the "Course progress" row, not the stat-card grid that UI-2-03/UI-3-01 fixed. A 37-URL sweep at 420px found only two overflowing pages: this one and the certificate page (UI-6-04).
**Repro:** sign in → 420×900 → `/dashboard` → compare `scrollWidth`/`innerWidth`.
**Fix direction:** make the progress row a min-width-0 grid/flex with wrapping columns below 640px; add `scrollWidth === innerWidth` to the dashboard mobile check.

### UI-6-07 — P2 — skip-link contrast missed by the r5 primary sweep
**Saw:** on eight pages in both themes, `.skip-link` computes to white `rgb(255,255,255)` on `rgb(255,88,51)` = 3.14:1 at 16px — the exact pairing UI-5-12 fixed for `.btn-primary` using dark ink. The skip link is the first Tab stop, so this is the first thing a keyboard/low-vision learner sees.
**Repro:** Tab once from a fresh page load; inspect computed colors.
**Fix direction:** route `.skip-link` foreground through `--primary-foreground` (dark ink) like the other primaries; include skip-links in `theme_check`'s contrast assertion.

### UI-6-08 — P2 — rebuilding Today discards a planner session
**Saw:** created a 25-min session for 2026-11-30 in `/study-plans`; `/today` showed "Learn bytes / 25 min" with "About 15 minutes" above it. After Mark done → Done for today → Build my day, Today shows only a generated "Learn bytes / 15 min" item (0 of 1 done) and "Done for today" is re-enabled (the UI-5-06 reset itself holds). `/api/study-plans` still contains both the 25-min row and a new 15-min row, so the planner session is stored but no longer visible on the page that r5 made its single view.
**Repro:** `/study-plans` → add today's session → `/today` → Build my day → compare the list with `/api/study-plans`.
**Fix direction:** render all of today's `/api/study-plans` rows after a rebuild (merge rather than replace), or delete/retire the generated row when it supersedes a planner row; derive "About N minutes" from the displayed items.

### UI-6-09 — P2 — deactivation leaves a stale signed-in nav
**Saw:** typed `DEACTIVATE`, clicked Deactivate; `#dataMessage` reads "Account deactivated. You have been signed out." and `/api/auth/me` is 401, but `#ul-identity` still shows "Round Six / Sign out" and `window.__ulIdentitySignedIn === true` until a reload. The same page then accepted REACTIVATE and a fresh login worked.
**Repro:** `/settings` → Your data → type DEACTIVATE → Deactivate → inspect nav and `/api/auth/me`.
**Fix direction:** call the shared identity painter with `null` in the deactivate success branch (as `__ulSignOut` does) and update the advisory/gated nav; keep the typed confirmation and inline messages as they are (both were honest and correct).

### UI-6-10 — P2 — pluralisation in two status messages
**Saw:** the review summary reads "Session finished. You reviewed 1 concepts." and the notifications subtitle reads "1 notifications, none unread" (`web/src/pages_notifications.ch:148` concatenates `total + ' notifications, none unread'`).
**Repro:** one-card review session → summary; one notification marked read → `/notifications`.
**Fix direction:** singularise both when the count is 1 ("1 concept", "1 notification") or use count-neutral wording ("Review complete", "Nothing unread").

### UI-6-11 — P2 — PWA head polish
**Saw:** SW registers and is `activated`, `/manifest.webmanifest` is valid with 192/512 icons, but the served lesson head has `<link rel="icon" href="data:,">` (blank) and no `theme-color` meta even though the manifest sets `theme_color: #112241`. Installability itself works; the browser tab/theme chrome gets no brand signal.
**Repro:** inspect `document.head` on a served lesson and the manifest JSON.
**Fix direction:** emit `<link rel="icon" href="/favicon.ico">` (200) and `<meta name="theme-color" content="#112241">` in the shared head patch.

## Regressions (with original IDs)

| Original ID | What regressed / recurred | Round-6 ID |
|---|---|---|
| UI-2-03 (class) | Dashboard overflows at 420px again, now via the progress rows rather than the stat grid | UI-6-06 |
| UI-5-12 (partial) | UI-5-12 fixed foreground-on-orange for primaries but left `.skip-link` white-on-orange; Light-theme orange-as-text was never covered and fails on ten pages | UI-6-07 / UI-6-02 |
| UI-4-03 / UI-5-01 (class) | The identity gate still derives "signed in" from a name instead of the session; a blank-name learner loses tools and sees "Sign in" | UI-6-01 |
| UI-5-04 (partial) | Today shows a planner session, but rebuilding the day hides it while leaving it in the API | UI-6-08 |

Explicitly **held** on this build (one assertion each): UI-5-01 progress recording; UI-5-02 onboarding's own-title/description and "Your starting lesson"; UI-5-03 review question + Show Answer; UI-5-04 planner session initially on Today; UI-5-05 coherent due counts; UI-5-06 Today rebuild reset; UI-5-07 rank/TOC contrast; UI-5-08 rating-specific feedback; UI-5-09 neutral dashboard copy; UI-5-10 More-menu panel `scrollWidth === clientWidth`; UI-5-11 orange dashboard links and onboarding primary in Dark; UI-5-13 review `aria-live`/focus; UI-5-14 no colon-terminated `data-can-do`; UI-5-15 Today subtitle; UI-5-16 note deletion announces "Note deleted." + "No notes yet."; UI-4-01 styled binread paywall; UI-4-10 `CPython's` / "1 module"; UI-4-11 manifest link; UI-3-06 Today persistence; UI-3-16 offline identity and indicator. Also held: front-course runner (valid expression → 11 tokens and agreeing trees; `a +` → "expected more input, reached end of source"), keyboard reachability with visible rings on ten pages, and the copy scan of 35 URLs (no stale "Sign in" while signed in, no `undefined`/`NaN`/`%%`/entities/internal paths — the one `undefined` was the legitimate phrase "undefined symbol").

## Not verified

- **Real Wiqis account embed / Google / passkey sign-in** — the account service's `frame-ancestors` CSP refuses `http://localhost`; only local API sessions were driven.
- **Paddle checkout / entitlement grant** — no purchaser account; only the styled 402 refusal and landing copy were checked. Whether "Download this course" (an offline cache operation) is intended for paid courses was not established.
- **A full 9-step guided journey end to end** — menus/checkpoints were driven individually; the r5 fix for the finish recap was verified through served `data-can-do` attributes, not a re-walked full journey.
- **Real typed account deletion** — only a wrong phrase was submitted; the account is intact and can still sign in.
- **OS-level accessibility settings** — 200% zoom, forced colours and reduced motion were not emulated this round; contrast was computed, not perceived.
- **Screen reader** — no NVDA/VoiceOver run; `aria-live` was inspected in the DOM only.
- **Certificate issuance through course completion** — no account had completed 24/24 concepts; one certificate row was seeded in the disposable DB to exercise the page.
- **Console errors on every page** — error hooks were not installed exhaustively; no JS error was observed in the flows driven (modal `alert()` calls were captured by stubbing).
- **`file://` static pages** — only served pages and CDP offline reloads were driven.
- **Cache-versioning behaviour of the service worker** — registration/offline reload were verified; no deploy-version bump was simulated.

## Summary by severity

| Severity | Count | IDs |
|---|---|---|
| P0 (blocking) | 0 | — |
| P1 (serious) | 2 | UI-6-01, UI-6-02 |
| P2 (polish) | 9 | UI-6-03 … UI-6-11 |
| **Total** | **11** | (4 regressions / partial recurrence of earlier IDs) |

No source file was edited, no commit was made and nothing was pushed. The work tree contains only this new report plus gitignored screenshots/scripts under `build/ui-audit-round-6/`.

## Round 6 — fix results (2026-11-30)

All 11 findings were fixed in source and re-driven in a real browser (browser-use's
own Chromium; the founder's Chrome profile was not used) at 1038×799, 768×900 and
420×900, in **both** themes for contrast. The r5 server was stopped, the final
binary `build/underlayer-ui-r6.exe` was built from `chemical.mod` with
`-bm-modules --no-cache` (exit 0), and restarted on 9200 with the **same**
disposable DB `./build/ui-verify.db`, `COURSES_DIR=./courses`,
`PUBLIC_BASE_URL=http://localhost:9200`. Static pages were regenerated (`elf` 25
pages, `front` 4 pages). The reported external toolchain mismatch on
`lang/libs/dom` did **not** reproduce; no compiler file was touched. Proof images
are in `build/ui-audit-round-6-fixed/` (21 PNGs, gitignored). **Nothing was
committed and nothing was pushed.**

| ID | Disposition | Files changed | Screenshot proof | Gate / browser evidence |
|---|---|---|---|---|
| UI-6-01 | FIXED | `content/src/lesson_identity.ch`, `web/src/handlers_auth.ch` | `01-dashboard-blank-name.png`, `02-dashboard-blank-name-420.png`, `03-lesson-tools-blank-name.png` | Fresh blank-name learner: `/api/auth/me` 200 with **all three name fields empty**; nav shows `r6blank-… / Sign out`, `__ulIdentitySignedIn=true`, 3 lesson tools measured ~87px, advisory hidden — at 1038 and 420. Root cause also fixed below the UI: profile rows were never created for the 2nd+ registration (`username=''` violates UNIQUE), and `display_name` is now an accepted additive alias; browser confirms `display_name:"R6 Alias"` round-trips. Both painters use the resolved `/api/auth/me` flag. |
| UI-6-02 | FIXED | `content/src/lesson_nav_css.ch` (new `--brand-text`: `14 90% 38%` Light / `11 100% 72%` Dark), 43 `.ch` files switched from `color: hsl(var(--primary))` to `color: hsl(var(--brand-text))`, 32 content files switched hardcoded `#6b7280` to `--muted-foreground`, plus `web/src/handlers_progress_page.ch`, `pages_analytics.ch`, `dashboard_assets.ch`, `auth pages`, `responses.ch`, `pages_help.ch`, `pages_legal.ch`, `pages_components.ch` | `05-progress-light.png`, `05-courses-light.png`, `05-dashboard-light.png`, `06-queue-badges-light.png` | Measured every visible leaf text node on all ten pages in both themes with computed `color`/effective background (dark-theme blank canvas resolved via `color-scheme: dark`): **0 failing nodes / 732 nodes Light, 0 / 732 Dark** (was 163). Amber stats `hsl(38 92% 32%)` = 4.87:1 on white; muted metadata raised. `theme_check.py` **77 checks passed** including new Light+Dark brand-text assertions and four negative plants. |
| UI-6-03 | FIXED | `web/src/handlers_certificates.ch` (whole page rewritten) | `07-certificate-1038-fixed.png` | **No `localhost:9000` anywhere** in the served document; verify URL is `http://localhost:9200/api/certificates/<id>` from `public_base_url()`, points at the real anonymous JSON verification record (fetch → 200), and the page now has the shared nav, Back to certificates, Print / Save as PDF, issuer explanation and a `main#main-content` landmark. Source check: no `append_view`/`append_html` in the page handler; `#html {}` + `#css {}` used; 7/7 source assertions pass. |
| UI-6-04 | FIXED | `web/src/handlers_certificates.ch` | `08-certificate-768-fixed.png`, `08-certificate-420-fixed.png` | 420px: `scrollWidth 405 <= innerWidth 420` (was 484), `.cert-verify` `scrollWidth 334 == clientWidth 334`, ID line wrapped; 768px: `753 <= 768`. `overflow-wrap: break-word` + `word-break: break-word` and reduced padding (the compiler's CSS parser rejects the `anywhere` keyword; declarations still go through `#css {}`). |
| UI-6-05 | FIXED | `web/src/pages_auth.ch` | `09-forgot-inline-error.png`, `10-reset-invalid-token.png`, `11-reset-mismatch-inline.png`, `12-reset-api-error-inline.png` | `window.alert` stub captured **zero** calls across all four paths. Forgot network error and API errors appear in `role="alert"`; success is `role="status"`. `/reset-password` with no token hides the form and shows an explicit visible `role="alert"` invalid-link state; mismatched passwords and API errors are inline. Source check: no `alert(` call remains. |
| UI-6-06 | FIXED | `web/src/dashboard_assets.ch` | `15b-dashboard-420-with-rows.png` | Re-driven with a **real** progress row present: at 420px `scrollWidth 405 <= innerWidth 420`, `body.scrollWidth 405`, `.my-nums` / `.my-track` right edge 175.6px, row wraps (`flex-wrap: wrap`) and the track fits. |
| UI-6-07 | FIXED | `content/src/lesson_nav_css.ch` | `05-progress-light.png`, skip-link focused in both themes | Focused first Tab stop computes `rgb(23,23,28)` on `rgb(255,88,51)` = 5.69:1 in Light **and** Dark (was white 3.14:1); `theme_check` asserts the skip-link rule and the negative plant. |
| UI-6-08 | FIXED | `web/src/pages_today.ch` | `13-today-planner-before.png`, `14-today-rebuilt-merged.png` | Exact repro: 25-min planner row visible with "About 25 minutes" → Mark done → Done for today → Build my day. After rebuild **both** rows render (`Learn bytes · 25 min · Done` and the generated 15-min row) and the goal reads "About 40 minutes", derived from displayed items. Generated rows supersede only other generated rows, so the UI-5-06 reset still holds. `today_plan_gate.py` 12/12. |
| UI-6-09 | FIXED | `web/src/pages_settings.ch` | `04-deactivated-nav-fixed.png` | After typing `DEACTIVATE`, `/api/auth/me` → 401 and the nav immediately becomes "Sign in", `__ulIdentitySignedIn=false`, no Sign out button — no reload. The shared guarded painter is called with `null`. |
| UI-6-10 | FIXED | `web/src/handlers_review_page.ch`, `web/src/pages_notifications.ch` | `17-review-summary-singular.png` | Review: page's own summary path with one card → "Session finished. You reviewed **1 concept**."; two cards → "2 concepts". Notifications: a fresh account's single notification reads "1 unread of **1 notification**" (no "1 notifications"). |
| UI-6-11 | FIXED | `web/src/responses.ch` | `16-pwa-head-fixed.png` | Served lesson head now has `<link rel="icon" href="/favicon.ico">` (fetch → 200) and `<meta name="theme-color" content="#112241">`; the manifest link is still present. Both insertions are idempotent in the shared head patch. |

### Build, tests and gates re-run against the final binary

- Server: `chemical.mod → build/underlayer-ui-r6.exe -bm-modules --no-cache`, **exit 0**; `/api/health` 200 and `/courses/elf/lessons/bytes` 200.
- Static: `build_static.sh elf` → 25 pages, `build_static.sh front` → 4 pages, both exit 0.
- Tests: `tests/chemical.mod → ../build/tests-ui-r6.exe --no-cache` built; final run **138 passed, 0 failed**. (One earlier run reported 137/138 on the known flaky `test_exercise_submit_grades_all_types`; two subsequent clean runs were 138/138 — no test was weakened.)
- `journey_quality_check.py --all --workers 8`: **369 passed, 0 failed**.
- `theme_check.py http://localhost:9200`: **ALL 77 CHECKS PASSED** (1 optional live-browser check skipped — Playwright/Chrome not driven here).
- `seo_surface_check.py`: **377 URLs consistent**.
- `security_check.py --port 9202 --db build/verify-ui-r6b.db`: **ALL 73 CHECKS PASSED** on a fresh throwaway server; server stopped afterwards.
- `anonymous_surface_check.py --base …:9200`: **0 failures** (94 routes, 4/4 gated pages).
- `quiz_parity_check.py --workers 8`: **332 passed, 1789/1789 options explained**.
- `explanation_check.py`: **366/366 traceable**, live submit PASS.
- `verify_graded_banks.py --existing`: **0 problem items**.
- `course_landing_contract.py --base …:9200`: **35/35 parity, 0 failures**.
- `specimen_link_check.py`: **0 failures** (served links not asserted by default — pre-existing).
- `metadata_check.py --require-migrated --base …:9200`: **35/35, 0 failures**.
- `proof_check.py --seed --base …:9200`: **0 failures**.
- `support_link_check.py --base …:9200`: **0 failures** (pre-existing `/privacy` warning about no `support@wiqis.com`).
- `discovery_check.py --base …:9200`: **0 failures**.
- `fsrs_roundtrip_check.py --base …:9200`: **10 checks, 0 failures**.
- `bearer_header_check.py`: **554 files, 0 failures**.
- r5 gates: `cookie_progress_gate.py` **10/10**, `review_card_gate.py` **11/11**, `today_plan_gate.py` **12/12**, `due_count_gate.py` **11/11**.
- Source audit (`build/r6_source_check.py`): **7/7** — certificate page uses macros only, no string-built markup, no hardcoded verify host, no native `alert()` in auth pages.

### Honest limits

- Real Wiqis account embed / Google / passkey sign-in was **not** driven (the account service's `frame-ancestors` CSP refuses `http://localhost`); local app sessions were used throughout.
- No certificate was earned through 24/24 completion — the seeded disposable-DB row from the finder was used to exercise the page and its API.
- The review singular copy was driven through the page's own `showComplete()` with `reviewed = 1`; a full one-card rating journey was not re-walked.
- Contrast was computed from CSS (with colour-scheme-aware canvas), not perceived; no screen reader, 200% zoom, forced-colours or reduced-motion emulation.
- `anonymous_write_check.py` was **not run** — it requires a release build, which is blocked by the externally reported toolchain mismatch. The debug server refuses to stand in for it.
- `overflow-wrap: anywhere` is not accepted by this compiler's CSS parser; `overflow-wrap: break-word` was used inside the `#css {}` macro instead. No macro bug was worked around with string concatenation.
