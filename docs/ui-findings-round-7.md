# Underlayer UI findings — round 7 (FINDER pass, regression sweep + new angles)

**Date:** 2026-11-30
**Build:** server already running at `http://localhost:9200/`, repo HEAD `2ac52e2` (r6 binary, regenerated static pages). I did not kill, rebuild or redeploy the server. The work tree was clean at start; the only tracked file I added is this report. Screenshots and audit scripts are in `build/ui-audit-round-7/` (gitignored).
**Standards applied:** `docs/learner-first-mandate.md`, `docs/ui-ux-design.md`; fix tables in `docs/ui-findings-round-{1..6}.md`.
**Constraint:** no source edits, no commit, no push.

## How I tested

- **Accounts:** registered seven new throwaway learners through the app's own `/api/auth/register` from browser JS (`ui-audit-r7`, `ui-blank-r7`, `ui-long-r7`, `ui-long2/3/4-r7`, `ui-unicode-r7`, `ui-uni-r7`, `ui-quote-r7`, `ui-amp-r7`, `ui-empty-r7`, `ui-nav-r7`, `ui-progress-r7`, all `AuditPass123!`) and reused the r1–r6 learners. Signed in from browser JS via `POST /api/auth/login` (HttpOnly cookie; the real account embed is CSP-blocked on localhost). `POST /api/auth/logout` was used for the anonymous pass. One due review card was seeded in the disposable `build/ui-verify.db` so the one-card summary could be driven from the UI; no production data was touched.
- **Browser:** browser-use's Chromium, one tab, viewports 1038×799, 768×900 and 420×900. AX tree + box models through CDP, computed styles/colours, real and programmatic clicks, `fetch` probes of the app's own APIs, `window.alert`/`window.onerror` stubs, `Page.addScriptToEvaluateOnNewDocument` for first-paint and alert capture, `Emulation.*` for `prefers-color-scheme`, `prefers-reduced-motion`, `forced-colors` and offline, plus `history.back()/forward()` and a 139-target internal-link crawl.
- **Regression sweep:** every r1–r6 fix table was read; each row was spot-checked with at least one concrete served-page assertion where mechanically possible. The "checks that held" section below records the assertions. Contrast was recomputed on 14 pages in both themes (869 leaf text nodes per theme) and on all six frozen guide pages, auth pages and the 404 page; only genuine user-visible failures are reported.
- **New angles:** rapid/repeated submits (triple form submits, six menu toggles, real double-click on the planner submit), browser history through onboarding and the lesson journey, anonymous vs signed-in direct URL access to 14 gated pages, long/unicode/quoted/special-character input (names, search queries, notes, FSRS import), first-paint theme recording, reduced motion, forced colours, focus after async Save/Deactivate/rating, empty-state copy on 14 pages with a fresh account, duplicate-ID scan of 34 pages, internal-link crawl of 139 targets, and served-page/source integrity scans (`localhost:9000`, `%%`, `&#39;`, `undefined`, `NaN`, `/api/`, pressure/gamification copy, `alert()`, empty Bearer).

## Findings — severity sorted

| ID | Sev | Page + viewport | Summary | Screenshot |
|---|---|---|---|---|
| **UI-7-01** | **P1** | `/dashboard`, lesson, all viewports — display name containing `"` | `/api/auth/me` returns **invalid JSON** for a name with a double quote; the nav identity painter's `JSON.parse` throws and a genuinely signed-in learner is rendered as anonymous ("Sign in", no Sign out, no lesson tools) | `s34-quote-name-anon.png` |
| **UI-7-02** | **P1** | `/today`, all viewports — account switching in one browser | A fresh learner sees the **previous learner's plan** ("About 40 minutes", two `Learn bytes` rows, one marked Done). Today's `localStorage` key uses a browser-wide `ul_guest_id`, not the signed-in account | `s34-today-leak.png` |
| **UI-7-03** | **P2** | `/dashboard`, 1038 and 768 — 120-character display name | The nav does not truncate: `documentElement.scrollWidth` is **1194 at 1038px** and **1431 at 768px**; `.nav-right` / the identity link are the offending boxes | `s34-longname-1038.png`, `s16-longname-420.png` |
| **UI-7-04** | **P2** | Registration, `/settings` profile, `/notes`, all viewports — non-ASCII input | Every non-ASCII character is replaced with `?` before it is stored: `测试用户` round-trips as `????????????`, and note text `测试 …` renders as `?????? …` | `s34-unicode-mangled.png`, `s27-note-unusual.png` |
| **UI-7-05** | **P2** | `/help`, `/shortcuts`, `/faq`, `/about`, `/terms`, `/privacy`, Light theme | 22 link nodes compute to `rgb(255,138,112)` on white/off-white (**2.21–2.3:1**, AA needs 4.5:1) when the chosen theme differs from the OS preference; the frozen pages pick `--brand-text` from `prefers-color-scheme`, not `data-theme` | `s5-light-help.png`, `s10-auth-theme.png` |
| **UI-7-06** | **P2** | `/forgot-password`, `/reset-password`, `/no-such-page`, both themes | White-on-brand-orange primaries and the 404 skip-link still compute **3.14:1** (`rgb(255,255,255)` on `rgb(255,88,51)`); the shared `--primary-foreground` fix never reached these standalone stylesheets | `s5-light-no-such-page.png`, `s9b-forgot-light.png` |
| **UI-7-07** | **P2** | `/forgot-password`, `/reset-password`, all viewports | Auth pages hard-disable stored themes (`$wiqisThemeAllowStored = false`): with `wiqis-theme=light` and an OS dark preference the page still paints dark and `data-theme` is permanently `system`, so the learner's saved choice is ignored | `s10-auth-theme.png` |
| **UI-7-08** | **P2** | `/courses/binread`, 1038/420 — paid-course landing | "See course passes" links to **`/account/purchase`, which 404s** on this app; the 402 lesson page correctly links to `https://account.wiqis.com/purchase`, so the two paywall entry points disagree | `s29-binread-buylink.png`, `s29-binread-402.png` |
| **UI-7-09** | **P2** | `/search?q=<500 chars>`, 1038/768/420 | The "Found 0 results for …" summary prints the raw query in an unbroken `<strong>`: `scrollWidth 4475` vs `innerWidth 1038` (and 4459 vs 420), creating a large horizontal scroll | `s27-longquery-420.png` |

## Detail

### UI-7-01 — P1 — a quoted display name makes a signed-in learner anonymous
**Saw:** registered `ui-quote-r7@test.dev` with display name `O"Neil`. `/api/auth/login` returns 200, and `/api/auth/me` returns HTTP 200 with the raw body `{"learner_id":…,"name":"O"Neil",…}`. `JSON.parse` on that body throws `SyntaxError: Expected ',' or '}' after property value in JSON at position 59`; `__ulIdentityResolved` is `true` but `__ulIdentitySignedIn` is `false`, the nav shows only "Sign in" and no Sign out. The same happens for `ui-unicode-r7@test.dev` (`测试 用户 <script> "quoted"` → position 81). Plain names, blank names, `<tag>` and `&` are unaffected; the previous round's blank-name fix itself still holds.
**Repro:** register with a display name containing `"`, log in, visit `/dashboard` or `/courses/elf/lessons/bytes`, compare `fetch('/api/auth/me')` with the nav.
**Fix direction:** escape strings at the `/api/auth/me` JSON boundary (the note/study-plan handlers already do this), and make the identity painter treat a parse failure or a non-200 as "unresolved/unknown" rather than as a definite signed-out answer, so one malformed profile field cannot strip gated controls.

### UI-7-02 — P1 — Today's plan leaks across accounts in the same browser
**Saw:** account A (`ui-audit-r6@test.dev`) has a two-session plan on `/today`. After logging out and logging in as a **fresh** account with `GET /api/study-plans` returning `[]` and `GET /api/today` returning `message:"Ready when you are"`, `/today` still renders "About 40 minutes", "Learn bytes · 15 min · Mark done" and "Learn bytes · 25 min · Done" with "1 of 2 steps done." The source of the rows is `localStorage['ul_today_plan_v1_' + ul_guest_id]` (`pages_today.ch:97-107`), where `ul_guest_id` is a single browser-wide value that never changes on account switch. Removing the `ul_today_plan_v1_*` keys restores the correct empty state ("About 0 minutes", "Nothing planned yet…").
**Repro:** sign in as A, build/retain a day on `/today` → sign out → register/sign in as B → open `/today` without clearing site data.
**Fix direction:** key the fallback (and `ul_guest_id`) by the authenticated learner id, or clear today-local state on sign-in/sign-out; the server answer already has the right empty state for B.

### UI-7-03 — P2 — long display names break the nav layout
**Saw:** a 120-character display name renders in full in `.ul-signin`. At 1038px `documentElement.scrollWidth = 1194`, `body.scrollWidth = 1194`; the offending boxes are `.nav-right` (right edge 1194, width 1170), `#ul-identity` (1194) and the identity link (1116). At 768px the overflow grows to 1431 because the mobile nav toggle is pushed off-screen; at 420px the mobile CSS truncates and there is no overflow. Names of 49/51 characters are fine.
**Repro:** register with a 120-character name → `/dashboard` at 1038 and 768.
**Fix direction:** `max-width` + `text-overflow: ellipsis` / `min-width: 0` on `.ul-signin` and `.nav-right`, keep the full value in the existing `title` attribute, and add a long-name overflow assertion at 1038/768.

### UI-7-04 — P2 — non-ASCII input becomes question marks
**Saw:** registering `显示名` (or a note containing `测试`) produces stored/served text made entirely of `?`: `/api/auth/me` returns `"name":"????????????"` and the nav shows the question marks; `POST /api/notes` with `测试 <script>…` returns an API record whose `content` begins `?????? <script>…`. ASCII quotes, `&`, `<tag>` and backslashes survive and are escaped/rendered safely.
**Repro:** register/note with a CJK or accented name/text, then read `/api/auth/me` or `/notes`.
**Fix direction:** preserve UTF-8 in the server's JSON string decoder and in the persistence layer; add a round-trip assertion for a non-ASCII display name and note body.

### UI-7-05 — P2 — guide-page link contrast follows OS preference, not the chosen theme
**Saw:** on `/help` with `wiqis-theme=light` and `prefers-color-scheme: dark`, all ten nav/content links compute `rgb(255,138,112)` on `rgb(255,255,255)` = **2.30:1** (on the off-white body 2.21:1). Counts: `/help` 10, `/shortcuts` 1, `/faq` 4, `/about` 2, `/terms` 2, `/privacy` 3. Root cause: each frozen page declares `@media (prefers-color-scheme: dark) { :root { --brand-text: 11 100% 72%; } }`, so an OS-dark learner who chose Light gets the dark-theme token on a light surface. Setting the OS preference to Light makes the same links `rgb(184,50,10)` and compliant.
**Repro:** set `wiqis-theme=light`, emulate OS dark, visit each guide page, inspect computed link colour/background.
**Fix direction:** drive the local token from `[data-theme="dark"]` on `<html>` (or consume the shared bundle token) instead of `prefers-color-scheme`, and include all six frozen pages in `theme_check.py`.

### UI-7-06 — P2 — white-on-orange foreground survives on standalone surfaces
**Saw:** the primary buttons on `/forgot-password` and `/reset-password` compute `rgb(255,255,255)` on `rgb(255,88,51)` = **3.14:1**, and on `/no-such-page` both `.skip-link` and `.btn btn-primary` compute the same pair in **both** themes. The shared app pages use `rgb(23,23,28)` (5.69:1); the frozen-style sheets still define `--primary-foreground: 0 0% 100%`. This is the exact pairing UI-5-12/UI-6-07 fixed elsewhere.
**Repro:** open either auth page or a 404, inspect computed colour of `.btn-primary` / `.skip-link`.
**Fix direction:** route those standalone rules through the shared `--primary-foreground` token (dark ink) and add a computed-contrast assertion for the auth/404 stylesheets.

### UI-7-07 — P2 — auth pages ignore the learner's saved theme
**Saw:** every served auth page starts with `window.$wiqisThemeAllowStored = false`, so the shared theme resolver's `get()` always returns `"system"`. Measured matrix: with OS Light and `wiqis-theme=dark`, `/forgot-password` stays at `data-theme=system`, `body` `rgb(252,250,248)`; with OS Dark and `wiqis-theme=light`, it stays dark (`rgb(9,9,11)`). On `/help` the same stored values correctly switch the page. DCL-first-paint recording showed no flash — the auth pages paint the wrong theme consistently, not transiently.
**Repro:** set a theme on `/dashboard`, emulate a different `prefers-color-scheme`, open `/forgot-password`.
**Fix direction:** let the auth pages use the fleet's stored theme (`window.$wiqisThemeAllowStored = true` or remove the override) so the pre-paint initializer resolves the same value as every other page.

### UI-7-08 — P2 — paid-course landing CTA is a dead link
**Saw:** a signed-in learner on `/courses/binread` sees "This course needs a pass. Your progress is saved. See course passes", where the latter is `<a href="/account/purchase">`. Fetching that URL returns **404 / "Page not found — Underlayer"**. The 402 lesson page (`/courses/binread/lessons/bin-header`) links to `https://account.wiqis.com/purchase`, which is correct; the two purchase paths disagree.
**Repro:** sign in → `/courses/binread` → click "See course passes".
**Fix direction:** point the landing-page link at the same public account URL used by the 402 page (derive it from shared config, not a local route).

### UI-7-09 — P2 — very long search query creates horizontal scroll
**Saw:** `/search?q=` + 500 `x` characters produces `documentElement.scrollWidth = 4475` at 1038 and 768 and `4459` at 420 (`innerWidth` 1038/768/420). The single offending node is the `<strong>` inside "Found 0 results for …", width 4418, with no wrapping. Short queries containing `<script>`, quotes, `&`, `%` or 500-character strings are all rendered as text (no `alert`, no literal entities, no injected scripts).
**Repro:** open `/search?q=` + a 500-character unbroken token at any viewport.
**Fix direction:** cap/truncate the echoed query in the summary (e.g. 80 chars + ellipsis) and add `overflow-wrap: anywhere` / `word-break: break-word` to the summary container; keep the full value in `title` if useful.

## Regressions (with original IDs)

| Original ID | What regressed / recurred | Round-7 ID |
|---|---|---|
| UI-6-02 | Light-theme brand-text contrast fix covered ten app pages but not the six frozen guide pages, where the token still follows the OS preference | UI-7-05 |
| UI-5-12 / UI-6-07 | Foreground-on-orange fix did not reach the auth and 404 standalone stylesheets | UI-7-06 |
| UI-4-03 / UI-5-01 / UI-6-01 (class) | The identity gate again reports a real session as anonymous, now because `/api/auth/me` emits invalid JSON for a quoted name | UI-7-01 |
| UI-3-06 (class) | Today's local persistence is day-keyed but not learner-keyed, so a different account inherits the previous plan | UI-7-02 |
| UI-1-08 / UI-2-10 (class) | Search's result summary is still unbounded when the query itself is very long | UI-7-09 |
| UI-4-01 (partial) | The 402 page's purchase link is correct, but the paid-course landing page's purchase CTA is a 404 | UI-7-08 |

## Checks that held (one concrete assertion each)

- **UI-6-01:** a blank-name cookie learner has `__ulIdentitySignedIn=true`, nav `ui-blank-r7 / Sign out`, and after `PUT /api/user/profile {display_name:"Alias Seven"}` the nav reads "Alias Seven".
- **UI-6-02 (app surface):** 0 failing leaf text nodes on ten app pages in both themes (869 measured per theme); the only real contrast failures were on the frozen/auth/404 surfaces above.
- **UI-6-03/04:** the certificate page has no `localhost:9000`, a working `200` `/api/certificates/<id>` verify URL, shared nav, Back and Print controls, `main#main-content`; `scrollWidth 405 <= innerWidth 420` and `.cert-verify` `334 == 334`.
- **UI-6-05:** with `window.alert` stubbed before navigation, zero calls on forgot network/API errors, mismatched reset and invalid token; `#forgot-error`/`#reset-error` are `role="alert"`, success is `role="status"`, no-token reset hides the form and shows an invalid-link message.
- **UI-6-06:** with real progress rows and a 420px viewport, `scrollWidth 405 <= 420` and no element's right edge exceeds 420.
- **UI-6-07:** focused first Tab stop on `/dashboard` computes `rgb(23,23,28)` on `rgb(255,88,51)` = 5.69:1 in both themes on app pages.
- **UI-6-08:** Today with a 25-min planner row + generated row keeps **both** after "Done for today → Build my day" and reads "About 40 minutes".
- **UI-6-09:** after typed `DEACTIVATE`, `/api/auth/me` is 401, `__ulIdentitySignedIn=false`, nav shows only "Sign in" without reload.
- **UI-6-10:** one-card review summary reads "Session finished. You reviewed 1 concept."; notifications read "1 notification, none unread".
- **UI-6-11:** lesson head has `<link rel="icon" href="/favicon.ico">`, `<meta name="theme-color" content="#112241">` and the manifest link.
- **UI-5-01:** a cookie learner's lesson read beacon moves `concepts_started` 0→1 and the pill reads "Read" (no sign-in advisory).
- **UI-5-02/03/13/15:** onboarding's final card names its own starting lesson; review card shows question → Show Answer → rating with `aria-live` regions and rating-specific feedback; Today's subtitle is the API message verbatim.
- **UI-5-04/05/06:** planner session appears on Today; due counts agree across APIs and pages (0 here); rebuilding Today resets completion and uses a generation counter.
- **UI-5-07/09/11/12:** dashboard rank/TOC text contrasts highly, no pressure copy ("costs more"/"worth more"/"got this wrong" absent), primary buttons dark-ink on orange on app pages, keyboard focus ring on search is solid orange 2px.
- **UI-5-08/14:** rating feedback is separate from the next card and finish hides it; `data-can-do` values are complete sentences ("You can now explain: …"), none instruction-shaped.
- **UI-5-10:** More submenu panel has `scrollWidth === clientWidth` at 1038/768/420 (206/206 at desktop); no document overflow.
- **UI-5-16:** deleting the only note through the lesson widget leaves "No notes yet." and `role="status"` "Note deleted.".
- **UI-4-01/10/11/12/13/14/15/16:** binread 402 is styled HTML with the correct external purchase URL; `/courses/front` shows `CPython's` and "1 module"; manifest link present; FSRS/settings buttons are orange; achievements copy is neutral; review uses real buttons/select; front-runner copy intact.
- **UI-4-02/03/04/05/07/08/09:** cookie-only study-plans/notes render real rows; lesson tools measure 87/55/133px when the full lesson is shown; theme choice survives reload; reading-control labels contrast ≈18:1; progress shows a single `%`; notification pill has its own line; colourblind filter applies to `.lesson .unit` only.
- **UI-3-04/05:** exact exported FSRS object round-trips ("Parameters imported."), and an out-of-range import shows an inline `role="alert"` with no NaN/Infinity.
- **UI-3-11/12/13/16:** guide pages inject a signed-in identity slot; public-proof page makes no share promise; 404 identity is muted; offline reload of a cached lesson shows `navigator.onLine=false`, "Offline — progress saved here" and the identity chip.
- **UI-2-06/07/08/09/10/15/16/17/18:** onboarding Continue is gated; quiz options stay enabled with neutral wrong / green correct feedback; Yes-feedback is announced; hint ladder gives "Hint shown" → "Answer: 256"; search count is one fraction and `?page=99` has a page-1 link; unknown lesson/private profile return styled 404s; apostrophes decode once; the hidden nav opener computes `display:none`.
- **UI-1-08/09/10/11/12/13/14/15/16/17/18:** course filters/tally derive from manifests, landing sign-in line is a link and hidden when signed in, search form has a label and orange button, guide copy fixed, learning path reads "35 courses | 336 lessons" (the separate "33 courses named by the three routes" is a derived route count, not a stale hardcode), no gamification toggles/pressure copy, anonymous home says "Start here", lesson `<h1>` present.

## New angles — negative results (no finding)

- **Rapid/repeated interaction:** three synchronous form submits produced "Settings saved." once and one form node; a real double-click on "Add to planner" produced exactly **one** plan row; six toggles of the nav menu ended at `aria-expanded=false` with no duplicated panels; triple search submit stayed on one form. No duplication was observed under human-scale input.
- **Back/forward:** onboarding advanced to step 5, `history.back()` → `/`, `history.forward()` → `/onboarding` with step 5 restored; the lesson journey back/forward returned to `/courses` and the lesson with exactly one journey shell and no stale active state.
- **Direct URL access:** after `POST /api/auth/logout` (`/api/auth/me` 401), all 14 gated pages returned a styled sign-in experience at the requested path with **no** learner name/id/email in the HTML; signed-in `/sign-in` renders the account placeholder without a contradictory nav.
- **Theme flash / motion / forced colours:** DCL and load-time backgrounds matched final paint for Light and Dark on `/dashboard`, lesson and `/help`; with `prefers-reduced-motion: reduce`, journey shell and onboarding transition/animation durations are `1e-05s`; with `forced-colors: active`, controls remain visible with high-contrast system colours.
- **Focus after async actions:** with a real keyboard Enter on Save Profile, Deactivate and a review rating, focus stayed on the acting control (or the announced status region) rather than being dropped to `body`.
- **Empty states:** `/notes`, `/bookmarks`, `/study-plans`, `/certificates`, `/review`, `/search`, dashboard and Today all give neutral, grammatical copy plus a next action on a fresh account; no "0 scores", no pressure wording.
- **Crawl / IDs / integrity:** 139 unique internal link targets crawled — only the UI-7-08 404, the intentional 402 paywall lessons, and the 404 page's own skip-link fragment answered non-200; no duplicate IDs on any of 34 pages; served pages contain no `localhost:9000`, `%%`, `&#39;`, `/api/` copy (except the certificate's real verify URL), hard-coded course count, `alert()` or empty Bearer header. The one `undefined` on `/courses` is the legitimate course description "undefined symbol"; "33 courses" on `/learning-path` is a derived route count, not the UI-1-14 defect.

## Not verified

- **Real Wiqis account embed, Google/passkey sign-in and `/account/purchase` in production** — the account service's CSP refuses localhost; only local API sessions and the served local 404 were driven. The UI-7-08 fix direction assumes the production host remains `account.wiqis.com`.
- **Paddle checkout / entitlement grant** — no purchaser account; only the styled 402 refusal and landing copy were checked.
- **Android client, real deletion, real certificate issuance** — no typed account deletion; the certificate examined was the r6 seeded row in the disposable DB.
- **OS-level assistive technology** — NVDA/VoiceOver, 200% browser zoom and real high-contrast themes were not used; reduced-motion and forced-colours were emulated via CDP only. First-paint theme was measured via computed styles, not perceived.
- **`file://` static pages and service-worker version bumps** — only served pages and one CDP offline reload were driven.
- **Every served `data-can-do` value and all 469 lessons** — the journey finish recap was checked through served attributes and a one-card review simulation, not a full nine-step walk of every lesson.
- **Human double-click on every form** — only Settings, planner, search and menu toggles were stress-tested; the note/feedback widgets were driven once each.

## Summary by severity

| Severity | Count | IDs |
|---|---|---|
| P0 (blocking) | 0 | — |
| P1 (serious) | 2 | UI-7-01, UI-7-02 |
| P2 (polish) | 7 | UI-7-03 … UI-7-09 |
| **Total** | **9** | (6 regressions / partial recurrences of earlier IDs; 3 genuinely new surfaces) |

No source file was edited, no commit was made and nothing was pushed. The work tree contains only this new report plus gitignored screenshots/scripts under `build/ui-audit-round-7/`.

---

## Round 7 — fix results (2026-11-30)

All 9 findings were investigated and driven again in a real browser (browser-use's
own Chromium, never the founder's logged-in profile) at 1038×799, 768×900 and
420×900 in both themes, after a rebuild. The r6 server was stopped; the final
binary `build/underlayer-ui-r7.exe` was built from `chemical.mod` with
`-bm-modules --no-cache` (**exit 0**) and restarted on 9200 with the SAME
disposable DB `./build/ui-verify.db`, `COURSES_DIR=./courses`,
`PUBLIC_BASE_URL=http://localhost:9200`. Static pages were regenerated (`elf` 25
pages, `front` 4 pages, both exit 0). Proof images and the three verification
scripts are in `build/ui-audit-round-7-fixed/` (gitignored). **Nothing was
committed and nothing was pushed.**

| ID | Disposition | Files changed | Screenshot | Gate / browser evidence |
|---|---|---|---|---|
| UI-7-01 | FIXED | `web/src/handlers_auth.ch`, `content/src/lesson_identity.ch`, `tools/profile_json_roundtrip_gate.py` (new) | `01-quote-name-dashboard.png`, `02-quote-name-lesson.png` | `/api/auth/me` now escapes every string through `underlayer_core::json_escape`; the quoted name round-trips as valid JSON and the nav stays signed in with Sign out + lesson tools. A new `__ulPaintIdentityUnknown()` treats a non-200, a `json()` rejection or a fetch failure as UNKNOWN, not definite signed-out, so one malformed field cannot strip gated controls. Browser: 4/4 assertions. New gate **9/9** with a negative plant proving raw `{"name":"O"Neil"}` is invalid JSON. |
| UI-7-02 | FIXED | `web/src/pages_today.ch`, `content/src/lesson_identity.ch`, `tools/account_switch_gate.py` (new) | `03-today-no-leak.png` | Today resolves `/api/auth/me` before reading its fallback and keys it `ul_today_plan_v1_<learner_id>`; sign-out clears all such keys. Exact repro in one browser: account A has a 25-min plan; fresh account B shows "Nothing planned yet." / "About 0 minutes" with no A row. New gate **12/12** (one cookie jar, two accounts) with a negative plant rejecting the old browser-wide key. |
| UI-7-03 | FIXED | `content/src/lesson_identity.ch` | `04-longname-1038.png`, `04-longname-768.png`, `05-longname-420.png` | `.ul-signin` is now `inline-block` with `max-width:100%`, `min-width:0`, `overflow:hidden`, `text-overflow:ellipsis`; `.nav-identity` capped at 16rem, Sign out `flex-shrink:0`. 120-char name: `scrollWidth` 1023≤1038, 753≤768, 405≤420; computed `text-overflow: ellipsis` and the full 120 chars remain in `title`. |
| UI-7-04 | DEFERRED (no in-repo fix: **not a product defect** — see below) | `tools/profile_json_roundtrip_gate.py` (new) | `06-cjk-roundtrip.png` | The finder's script was piped through PowerShell 5.1 with `OutputEncoding=us-ascii`, so literal CJK became `?` **before** reaching the browser. Evidence: (a) raw UTF-8 bytes register → `/api/auth/me` → SQLite → `/api/notes` all preserve `e6b58be8af95e794a8e688b7`; (b) a browser request built with `String.fromCharCode(0x6d4b,…)` round-trips exactly in `/api/auth/me` and `/api/notes`. There is no server decoder or persistence defect to patch; a "fix" would be a fake. Gate **9/9** asserts the quoted+CJK name and note body round-trip, with a `?`-substitution negative plant. |
| UI-7-05 | FIXED | `web/src/pages_help.ch`, `web/src/pages_legal.ch`, `web/src/pages_auth.ch`, `web/src/pages_auth_embedded.ch`, `web/src/pages_components.ch`, `web/src/responses.ch`, `tools/theme_check.py` | `07-guide-light-osdark.png`, `07-guide-dark-oslight.png` | All six frozen pages + auth/404 sheets now drive `--brand-text` from `[data-theme="dark"]`, not `prefers-color-scheme`. OS-dark + stored-light now computes `rgb(184,50,10)` (6.0:1 on white); OS-light + stored-dark computes `rgb(255,138,112)` (8.64:1 on the dark surface). 6 pages × 2 matrices passed. |
| UI-7-06 | FIXED | `web/src/pages_auth.ch`, `web/src/responses.ch`, `tools/theme_check.py` | `08-auth-forgot-password-oslight.png`, `09-404-light-osdark.png`, `12-no-such-page-light.png` | Auth and 404 standalone sheets now declare the shared dark `--primary-foreground: 240 10% 10%`. On the 404 it uses `html:root:root` because the frozen `app.css` declares `html:root { --primary-foreground: 0 0% 100% }` *after* the inline sheet. Forgot/reset buttons and 404 `.skip-link`/`.btn-primary` compute `rgb(23,23,28)` on `rgb(255,88,51)` = **5.69:1** in both themes (was 3.14:1). 8/8 dedicated browser assertions. |
| UI-7-07 | FIXED | `web/src/pages_auth.ch`, `tools/theme_check.py` | `08-auth-forgot-password-oslight.png`, `08-auth-reset-password-osdark.png` | Both recovery pages call `WiqisTheme(&mut page, true)`; `$wiqisThemeAllowStored` is now true, `data-theme` resolves to the stored value, and body background follows it. Matrix (OS light/dark × stored light/dark) passes on both pages. The `/login`/`/register` embedded pages keep their deliberate `false` — asserted separately, not weakened. |
| UI-7-08 | FIXED | `web/src/handlers_lessons.ch`, `content/src/course_landing.ch` | `10-binread-cta.png` | The handler stamps `data-purchase-url` from `underlayer_web::purchase_url()` (→ `underlayer_core::account_url()`), escaped; the landing JS reads it instead of the local `/account/purchase`. Both the landing CTA and the 402 lesson page now point at `https://account.wiqis.com/purchase`; browser asserts equality. |
| UI-7-09 | FIXED | `web/src/pages_search.ch`, `web/src/search_assets.ch`, `tools/discovery_check.py` | `11-longquery-1038.png`, `11-longquery-768.png`, `11-longquery-420.png` | Echo is capped at 80 bytes (trimmed to a UTF-8 boundary) + `...`, with the full 500-char query in `title` on the count `<p>` and the `<strong>`; `word-break: break-word` added (this compiler rejects `overflow-wrap:anywhere`). At all three widths `scrollWidth ≤ innerWidth`, summary length <150 and `title` length 500. |

### Build, tests and gates re-run against the final binary

- Server build: `chemical.mod → build/underlayer-ui-r7.exe -bm-modules --no-cache`, **exit 0**. Static: `build_static.sh elf` 25 pages, `build_static.sh front` 4 pages, exit 0. Smoke: `/api/health` 200.
- Tests: `tests/chemical.mod → ../build/tests-ui-r7.exe --no-cache` built; **138 passed, 0 failed**. Two back-to-back runs before cleaning stale throwaway DBs showed a 137/138 then 126/138 cascade (`database is locked` / `no such table`); after deleting those generated test DBs a clean run was 138/138. No test was weakened.
- `journey_quality_check.py http://localhost:9200 --all --workers 8`: **369 passed, 0 failed**.
- `theme_check.py http://localhost:9200` (**extended**): **ALL 108 CHECKS PASSED** (1 optional live-browser check skipped). New section 9 covers the six frozen pages, auth and 404 sheets with two negative plants; the old "auth ignores stored choice" assertion was **reversed with a documented reason** for the two recovery pages, while `/login`/`/register` keep the original assertion.
- `seo_surface_check.py`: **377 URLs consistent**. `security_check.py --port 9202 --db build/verify-ui-r7.db`: **ALL 73 CHECKS PASSED** on a fresh throwaway server, stopped afterwards.
- `anonymous_surface_check.py`: **0 failures** (94 routes, 4/4 gated pages). `quiz_parity_check.py --workers 8`: **332 passed, 1789/1789 options explained**. `explanation_check.py`: **366/366 traceable**, live submit PASS. `verify_graded_banks.py --existing`: **0 problem items**.
- `course_landing_contract.py`: **35/35 parity, 0 failures**. `specimen_link_check.py`: **0 failures** (downloadable bundles skipped by default — pre-existing). `metadata_check.py --require-migrated`: **35/35, 0 failures**. `proof_check.py --seed`: **0 failures**. `support_link_check.py`: **0 failures** (pre-existing `/privacy` warning). `discovery_check.py`: **0 failures** after its `parse_count` regex was updated for the new `title` attribute, with **2 negative plants + a positive control** (selftest `plants rejected + positive control`; no gate disabled). `fsrs_roundtrip_check.py`: **10 checks, 0 failures**. `bearer_header_check.py`: **554 files, 0 failures**.
- r5 gates: `cookie_progress_gate.py` **10/10**, `review_card_gate.py` **11/11**, `today_plan_gate.py` **12/12**, `due_count_gate.py` **11/11**. New gates: `profile_json_roundtrip_gate.py` **9/9**, `account_switch_gate.py` **12/12**.
- Browser: `verify_all.py` **40/40**, `verify_404.py` **8/8**, `regressions.py` **9/9** (blank-name identity, anonymous gating, More-submenu overflow at 1038/768/420, lesson tools, no-alert auth errors, styled 402, planner-on-Today). Layout/overflow findings were driven at 1038/768/420 and theme findings in both themes; a supplementary "every finding × every width × both themes" matrix was attempted but the browser harness lost its CDP target (`Inspected target navigated or closed`) partway through, so the three stable scripts above are the browser evidence of record. Held behaviour from r1–r6 was not broken.

### Honest limits

- **UI-7-04 is not a source fix.** The defect was in the finder's harness pipe; both the raw-byte and browser-constructed CJK paths are verified intact. No server/persistence file was changed for it. If the real production client were found to send `?` for non-ASCII (unlikely — `JSON.stringify` emits UTF-8), the new gate would catch it.
- The real Wiqis account embed / Google / passkey sign-in and Paddle checkout were **not** driven (the account service's CSP refuses localhost). The UI-7-08 fix assumes the production host remains `account.wiqis.com`, as the 402 page already did.
- Contrast was computed from CSS/computed styles, not perceived; no NVDA/VoiceOver, 200% zoom or real high-contrast OS theme.
- `anonymous_write_check.py` was **not run** — it requires a release build; the debug binary refuses to stand in for it (same limitation as r5/r6).
- The supplementary all-widths × both-themes matrix script (`build/ui-audit-round-7-fixed/matrix2.py`) hit a browser-harness CDP detach; it is **not** counted as evidence. The individual scripts above carry the assertions at the specified widths/themes.
- No checker, gate, rate limit or security guard was disabled; all API changes are additive JSON. No commit, no push.
