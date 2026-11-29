# Underlayer UI findings — round 2 (FINDER pass)

**Date:** 2026-11-29
**Build:** server already running at `http://localhost:9200/`, repo HEAD `face551`, disposable DB, throwaway learner `ui-audit-45105@test.dev` / `AuditPass123!`. I did not kill, rebuild or redeploy the server. Work tree was clean at start and remains clean apart from this report. Screenshots are in `build/ui-audit-round-2/` (gitignored).
**Standard applied:** `docs/learner-first-mandate.md` and `docs/ui-ux-design.md`.
**Constraint:** I edited no source, made no commit and pushed nothing.

## How I tested

- **Viewports:** desktop 1038×799 (default browser) and mobile 420×900 via `Emulation.setDeviceMetricsOverride`. I measured `document.documentElement.scrollWidth` against `window.innerWidth` on home, courses, search, dashboard, settings, today, lesson and 404.
- **Signed in locally** through the app's own `/api/auth/login` from browser JS (HttpOnly cookie), after `localStorage.clear()` where a fresh journey was wanted. The account was later deactivated and reactivated through the real Settings UI, then signed in again.
- **Journeys driven:** all 7 onboarding steps with real inputs (plus a second skip/no-input pass and re-entry); the complete 9-step `bytes` journey twice (note field, recall answer via "I had it", quiz wrong→correct, pause/resume, deep dive/return, finish); energy check-in; hint ladder 1–3; all five Settings tabs with save, validation, export/import, optimise and deactivate/reactivate; Today build/complete; `/u/<username>` public proof with public and private visibility; search filters, zero results, pagination bounds and keyboard traversal.
- **Pages visited:** `/`, `/courses`, `/courses/elf`, `/courses/elf/lessons/bytes`, `/search` (several queries), `/learning-path`, `/dashboard`, `/today`, `/settings`, `/u/ui_audit_2`, `/onboarding`, `/support`, `/help`, `/shortcuts`, `/faq`, `/about`, `/privacy`, `/terms`, `/sign-in`, `/register`, `/no-such-page`, plus an unknown lesson URL.
- **Techniques:** AX tree and box models via CDP; computed styles for focus rings, feedback colours and text sizes; form-label association via `labels`/`aria-label`; programmatic and real-coordinate clicks; `Network.emulateNetworkConditions` for one offline reload.
- **Note on artifacts:** `press_key("Space")` is unreliable in this harness; where spaces mattered I used `type_text`/JS input events. Onboarding diagnostic questions are drawn from a verified bank and differ between fresh runs — that is expected, and I did **not** treat the changing first question as a defect.

## Round-1 fix verification (at a glance)

Held: dashboard dev comments gone + username/Sign out in nav; settings Profile loads via cookie, no gamification toggles; quiz wrong→correct is correctable with correct option highlighted; recall gates have a text-answer path; sign-in fallback does appear (but slowly, see UI-2-11); courses Beginner filter removed and zero-result state present; search labels stacked and query label visible; help/path/home headline copy updated; lesson `<h1>` present; finish recap present. Keyboard focus rings are visible on nav, search fields/buttons, quiz options and settings buttons; no text below 12px was found outside the lesson a11y buttons (UI-2-13); no horizontal overflow except the mobile dashboard (UI-2-03).

Two round-1 issues have **regressed** and are listed with their original IDs below (UI-2-17, UI-2-18).

## Findings — severity sorted

| ID | Sev | Page + viewport | Summary | Screenshot |
|---|---|---|---|---|
| **UI-2-01** | **P1** | `/settings` → Account & Learning, desktop + mobile | `PUT/GET /api/user/settings` and `/api/user/learning-preferences` reject the browser's session cookie with 401; the UI says "Session expired — please sign in again" although the learner is signed in, and nothing persists | `66-settings-save-401.png`, `67-settings-prefs-401.png` |
| **UI-2-02** | **P1** | `/today`, desktop + mobile | A built plan's items are plain `<span>` text: no link to the lesson, no per-item action. The only controls are "Build my day" and one all-or-nothing "Done for today" | `39-today-plan.png`, `40-today-done.png` |
| **UI-2-03** | **P1** | `/dashboard`, 420px | Horizontal overflow: the layout forces the viewport to 452px and the fourth stat card ("Review due") is cut off; header renders "UnderlayerUI Audit" with no gap | `44-mobile-dashboard.png` |
| **UI-2-04** | **P1** | Lesson deep dive, desktop + 420px | "Deep dive — the full technical reference" restores bright white legacy lesson chrome (progress ribbon and a second white bar) into the dark theme, with large empty white space | `32-lesson-deep-dive.png`, `47-mobile-lesson.png` |
| **UI-2-05** | P2 | `/onboarding` step 5, desktop + mobile | Copy says "Five questions from the course's verified bank" but six questions are rendered and gated | `15-onboarding-diagnostic.png` |
| **UI-2-06** | P2 | `/onboarding` steps 2–4, desktop | "Continue" is enabled with no choice selected; the personalisation click-through can be completed without answering anything | `79-onboarding-continue-no-choice.png` |
| **UI-2-07** | P2 | Lesson step 6, desktop | Correct quiz feedback is rendered in error orange (`rgb(255,88,51)`), the same colour as "Not quite"; after correcting a wrong answer the older "Good try. Here is why…" action feedback remains | `29-lesson-step6-wrong.png`, `30-lesson-step6-right.png` |
| **UI-2-08** | P2 | Lesson quiz steps, desktop | "Was this helpful?" Yes and No produce no visible acknowledgement — `.feedback-thanks` ("Thanks!") stays `hidden` after either click | `75-lesson-feedback-no.png` |
| **UI-2-09** | P2 | Lesson deep dive, desktop | The three-step hint ladder (Conceptual → Directional → Reveal and continue) shows the same text at every rung; the final rung reveals the hint1 sentence, not the answer ("256") | `60b-lesson-hint-ladder.png` |
| **UI-2-10** | P2 | `/search`, desktop | Combined filters produce "Found 2 of 114 of 336 concepts for byte" (double fraction); `?q=byte&page=99` shows "Found 114…" and pagination 1–5 but zero results and no empty state | `50-search-combined.png`, `78-search-page99-empty.png` |
| **UI-2-11** | P2 | `/sign-in`, desktop | After the account frame is CSP-blocked the page sits as a blank grey broken-document panel for ~10s before the fallback appears; "Retry sign-in" then produces no visible change (iframe stays hidden, no "Retrying…" state) | `08b-signin-after-wait.png`, `08c-signin-10s.png`, `55-signin-retry.png` |
| **UI-2-12** | P2 | `/help`, `/shortcuts`, `/faq`, `/about`, `/privacy`, `/terms`, desktop | These frozen guide pages have their own nav with no "Sign in" link and no signed-in identity/sign-out, yet the copy says "Choose **Sign in** in the top navigation, then Create account" | `09-help.png`, `63-help-nav-links.png` |
| **UI-2-13** | P2 | `/settings` and lesson deep dive, desktop | All settings `<label>`s lack `for`/`aria-label` (e.g. `<label>Display Name</label><input id="display_name">`); deep-dive fill-blank/exercise inputs are unlabeled; a11y buttons render at 10.4px; headings jump H2→H4 | `53-settings-labels.png`, `32-lesson-deep-dive.png` |
| **UI-2-14** | P2 | `/` anonymous, desktop + mobile | "START HERE" is now correct, but the two CTAs still say "Continue where you left off" and "Continue this course" — an anonymous visitor has no progress to continue | `73-anon-home.png` |
| **UI-2-15** | P2 | `/courses/elf/lessons/no-such-lesson`, desktop | Unknown lesson returns a bare JSON body `{"error":"lesson not found"}` in the browser — no styled 404, nav or recovery link | `72-lesson-404.png` |
| **UI-2-16** | P2 | `/u/<username>` when private, desktop | Privacy is respected, but the page is a bare "Not found" text with no nav, heading or explanation | `54-private-profile.png` |
| **UI-2-17** | P2 | `/search?q=byte`, desktop + mobile — **REGRESSION of UI-1-12** | Literal HTML entities are still printed in result titles/snippets: `Read a Backend&#39;s Decisions Back Out of the Bytes` and `…x86-64&#39;s two-byte SYSCALL…` | `59-search-entity.png`, `06-search.png` |
| **UI-2-18** | P2 | `/no-such-page`, desktop + mobile — **REGRESSION of UI-1-02** | The 404 renderer's CSS overrides `[hidden]` with `display:block`, so the hidden fallback `.ul-nav-signin` is visible: anonymous visitors see "Sign in" twice, signed-in visitors see "UI Audit", "Sign out" **and** "Sign in" | `07-404-signed.png`, `74-anon-404.png`, `48-mobile-404.png` |

## Detail

### UI-2-01 — P1 — Settings Account/Learning are unusable for cookie sessions
**Evidence:** signed in (`/api/auth/me` returns the learner), `GET /api/user/settings` and `GET/PUT /api/user/learning-preferences` return `401 {"error":"unauthorized"}`. Real clicks on Save Settings / Save Preferences show the inline `role="alert"` message "Session expired — please sign in again."; after reload `#theme` is back to `system` and `#daily_goal_minutes` back to `10`.
**Repro:** sign in → `/settings` → Account → change Theme → Save Settings → reload; repeat on Learning with Daily Learning Goal.
**Fix direction:** `web/src/handlers_settings_api.ch:8-34` `settings_get_learner_id` reads only `Authorization: Bearer`. Use the shared `resolve_session_token` from `web/src/handlers_auth.ch:82-98` (Bearer wins, HttpOnly cookie fallback), as was done for profiles in round 1. Then reword the 401 branch: "Session expired" is wrong when the cookie was simply ignored. Keep the inline `role="status"`/`role="alert"` pattern; no alert popups were seen here.

### UI-2-02 — P1 — Today plan is a dead end
**Evidence:** after Build my day the list contains `<li><span>Learn bytes</span><span class="today-kind">20 min</span></li>`; neither the label nor the row is clickable and there is no checkbox. Clicking Done for today only changes the button to "Saved for today"; no summary of what was done is shown.
**Repro:** sign in → `/today` → Build my day → try to click "Learn bytes".
**Fix direction:** `web/src/pages_today.ch:101-112` — render the left label as an `<a>` to the lesson for that `item.concept_id` (the stylesheet already defines `.today-list a`), and add a per-item completion control or at least a "Open lesson" affordance. Give "Saved for today" a short recap of the plan.

### UI-2-03 — P1 — Dashboard overflows at 420px
**Evidence:** `document.documentElement.scrollWidth = 452` with `innerWidth = 452` when the browser requests a 420px viewport. Offending nodes are the stat cards `.hBkeqWZ`/`.rC8G1vp` and the text `Review due` at x≈432; the fourth card is clipped. The header renders `UnderlayerUI Audit` with no separator before the Sign out button.
**Repro:** sign in → emulate 420×900 → `/dashboard`.
**Fix direction:** `web/src/dashboard_assets.ch` — make the four stat tiles wrap or scroll in a 2×2 grid below ~640px (`min-width:0`, `flex-wrap`, or `grid-template-columns:repeat(2,minmax(0,1fr))`). Add a gap to the mobile nav identity in the shared nav CSS. Recheck `scrollWidth === innerWidth`.

### UI-2-04 — P1 — Deep dive restores light-theme chrome inside the dark theme
**Evidence:** after "Deep dive — the full technical reference" the top of the lesson shows a white rounded ribbon (`Concept 1 of 24 in Fundamentals | Not started yet | Next: Binary Representation`) and a second blank white bar, while the rest of the page uses `rgb(9,9,11)` card backgrounds. The "Not started yet" badge and white-on-white areas persist on the 420px view too.
**Repro:** lesson → Start the journey → Deep dive (or the finish card's deep-dive button).
**Fix direction:** in the legacy lesson CSS / journey shell deep-dive toggle, map the lesson ribbon and nav chips to `hsl(var(--card))` / `hsl(var(--foreground))` / `hsl(var(--border))` tokens (as the guided journey already does), and remove the empty second bar.

### UI-2-05 — P2 — Diagnostic says five questions, shows six
**Evidence:** step 5 heading "A quick check", subtitle "Five questions from the course's verified bank…"; the rendered `#ob-diagnostic` contains six `.ob-q` nodes, numbered 1–6, and Continue stays disabled until all six are answered. Reproduced on multiple fresh runs with different question sets.
**Fix direction:** in the onboarding page source, derive the count from the actual question list (or reduce the sample to five) rather than hard-coding "Five".

### UI-2-06 — P2 — Onboarding choice steps do not require a choice
**Evidence:** at step 2 ("Why are you here?") clicking Continue with no option selected advances straight to step 3 with the active dot moved; the same happens on steps 3 and 4. No validation message appears.
**Repro:** `/onboarding` → Start learning → Continue (without clicking a choice).
**Fix direction:** disable Continue until a choice is selected on the three choice steps, or show an inline "Pick the closest answer — you can change it later" message. Keep the diagnostic step's existing disabled-Continue behaviour.

### UI-2-07 — P2 — Correct answer feedback uses the error colour and keeps the wrong-answer note
**Evidence:** after clicking 32 then 65 in step 6, `.quiz-feedback` text is `rgb(255,88,51)` for both "Not quite." and "Correct."; the `journey-action-feedback` box still reads "Good try. Here is why: 0x41 is 4*16 + 1 = 65…" after the correct answer. `.quiz-option.correct` and `.quiz-option.wrong` use the same orange tint/border.
**Fix direction:** `content/src/journey_shell.ch` / `journey_actions.ch` — use a success green token for correct feedback and a neutral (not orange) tint for the correct option; clear or replace `journey-action-feedback` when the learner corrects an answer.

### UI-2-08 — P2 — Helpfulness feedback is a one-way control
**Evidence:** clicking Yes (and then No) on `.feedback-btn` leaves `<span class="feedback-thanks" hidden>Thanks!</span>` unchanged; no visible state change, no aria-live announcement.
**Fix direction:** in the quiz feedback widget, unhide `.feedback-thanks`, hide/disable the two buttons, and keep the container's `aria-live` so screen readers hear the acknowledgement.

### UI-2-09 — P2 — Hint ladder has three labels but one hint
**Evidence:** on the first deep-dive exercise ("How many distinct values can a single byte represent?"), three clicks change the button Conceptual hint → Directional hint → Reveal and continue → Revealed, but the hint paragraph stays "A byte has 8 bits." every time; the "Continue anyway" button appears without ever revealing "256". `web/src/handlers_exercises.ch:349-367` falls back to `hint1` when `hint2`/`hint3` are absent; the ELF manifest only seeds `hint1`.
**Fix direction:** if levels 2/3 are not authored, do not offer a three-rung ladder — label the single rung "Show the hint", or derive a directional hint and a final answer from the exercise's verified `explanation` (never invent a format claim). Keep that derivation in the repository/handler, not in the UI.

### UI-2-10 — P2 — Search count grammar and out-of-range pagination
**Evidence:** with query `byte`, Course=`elf`, Difficulty=`beginner`, summary reads "Found 2 of 114 of 336 concepts for byte." with no explanation of the three numbers. `/search?q=byte&page=99` shows the "Found 114 of 336 concepts for byte." line, page links 1–5, and an empty result area.
**Fix direction:** `web/src/pages_search.ch` — render one clear count ("2 results for byte in ELF/beginner, from 336 concepts"), and when the requested page has no items show the same "Nothing matched …" empty state with a link back to page 1 (or clamp the page to the last valid one).

### UI-2-11 — P2 — Sign-in fallback is slow and Retry gives no feedback
**Evidence:** on `/sign-in` the blocked `https://account.wiqis.com/login?next=close` frame paints a 600px grey broken-document panel; the fallback text/Retry only appears after roughly 10 seconds (hidden at 1s, 4s and 6s checks). Clicking Retry leaves the iframe `hidden`, the fallback visible and no "Retrying…" status even after 11s. Source: `content/src/embedded_auth.ch:349-378` shows a 5s watcher plus a probe whose `ok=false` path immediately restores the fallback.
**Fix direction:** show a calm "Opening the account page…" placeholder instead of the raw frame while probing; shorten the bounded wait; on Retry, display a transient status before re-probing and say plainly that the embedded page is blocked by this browser when the probe fails. This remains environment-limited by the account service's `frame-ancestors` CSP on localhost.

### UI-2-12 — P2 — Guide pages contradict their own navigation
**Evidence:** `/help` copy (round-1 fix) says "Choose **Sign in** in the top navigation, then select **Create account**…"; the `.help-nav` contains only Underlayer / Help / Shortcuts / FAQ / About. Signed in, these six pages show no "UI Audit" identity and no Sign out.
**Fix direction:** either add a Sign in/identity link to the shared guide-page nav (these pages are pre-rendered, so the account link must be injected client-side) or change the copy to name a real path: "Open /sign-in, then Create account on the Wiqis account page."

### UI-2-13 — P2 — Programmatic labels and small text in forms
**Evidence:** `[...labels]` in `/settings` are all `<label>Text</label>` with no `for`, and `#display_name`, `#username`, `#bio`, … have no `labels` array or `aria-label`. Deep-dive `.fill-blank` and `.exercise-input` inputs are likewise unlabeled. Display & accessibility buttons (NV/P/D/T) compute to `10.4px`. Deep-dive headings go H2 → H4 with no H3.
**Fix direction:** in `web/src/pages_settings.ch` wrap each input in its `<label>` or add `for`/`id` pairs (and keep the visible text); in the lesson components add `aria-label` to exercise inputs; raise the a11y button font-size to at least 12px and insert H3 headings where needed. Keyboard focus rings themselves were verified visible (e.g. `.ul-signout` outline `rgb(255,88,51) solid 2px`; search inputs border + `box-shadow` on focus).

### UI-2-14 — P2 — Anonymous home still implies personal progress
**Evidence:** anonymous `/` shows "START HERE" (round-1 fix) but the primary CTA is "Continue where you left off" and the course link is "Continue this course".
**Fix direction:** `web/src/handlers_home.ch` / `home_assets.ch` — branch those two strings on auth state: "Start the first lesson" / "Open this course" for anonymous visitors, "Continue where you left off" only for a learner with saved progress.

### UI-2-15 — P2 — Unknown lesson returns raw JSON
**Evidence:** `/courses/elf/lessons/no-such-lesson` renders exactly `{"error":"lesson not found"}` as the whole page.
**Fix direction:** route missing lesson IDs through the styled `page_not_found` handler used by `/no-such-page` (with nav, "Browse the courses", Home and Search links) while keeping the JSON error for `/api/*`.

### UI-2-16 — P2 — Private profile is a bare text response
**Evidence:** with `#visibility=private` saved, `/u/ui_audit_2` renders a single "Not found" line at the top-left of a dark page; no heading, nav or explanation. The public version renders correctly with counts and empty states.
**Fix direction:** `web/src/handlers_settings.ch:29-42` `handle_profile_page` — keep the 404 status (do not leak existence) but return the standard not-found page with nav and a neutral "That record is not available" line.

### UI-2-17 — P2 — REGRESSION of UI-1-12: entities in search results
**Evidence:** `/search?q=byte` result link text "Read a Backend&#39;s Decisions Back Out of the Bytes"; other snippets show `x86-64&#39;s`. Round-1's fix table claims the apostrophe was rendered correctly.
**Fix direction:** decode entities once at the boundary where the search handler/template builds `result-snippet` and result-title text, or escape the stored text at ingestion and emit raw text in `#html`. Add a regression assertion for a title/snippet containing an apostrophe.

### UI-2-18 — P2 — REGRESSION of UI-1-02: duplicate "Sign in" on 404
**Evidence:** `/no-such-page` DOM contains the real `.ul-signin` link plus `<a class="nav-link ul-nav-signin" hidden>Sign in</a>`; the hidden link computes to `display:block` and has a 67×39px box. Anonymous: "Sign in" appears twice. Signed in: nav shows "UI Audit", "Sign out" and "Sign in".
**Fix direction:** add `[hidden] { display: none !important; }` to the nav CSS (or scope `.ul-nav-signin[hidden] { display:none }`) in the shared nav assets **and** the 404/not-found stylesheet, then assert only one auth control is visible in both states.

## Not verified

- **Real Wiqis account embed / Google / passkey sign-in:** the account service's `frame-ancestors` CSP refuses `http://localhost:9200`; only the in-repo fallback was exercised. A Retry attempt cannot succeed here even if the control were perfect.
- **Paddle checkout / paid entitlements:** `paid_gating_enabled: "off"` on this server; no payment flow was driven.
- **Share-token route:** the public proof page mentions `/api/progress/shared/:token` but contains no share link or token to follow.
- **Android client:** out of scope.
- **Console errors:** an exhaustive error hook was not installed on every page this round; no JS errors were observed in the flows driven.
- **200% zoom, high-contrast and reduced-motion preferences:** only the in-lesson colour-blind toggles were inspected; OS-level preference emulation was not driven.
- **True offline/static mode:** one CDP offline reload of the served lesson succeeded from cache but also reverted the nav to "Sign in"; `file://` static pages were not opened, so backend-optional offline behavior was not fully verified.
- **Deletion of the throwaway account:** deactivate/reactivate were exercised; "Delete my account" was not.
- **Deep-dive technical accuracy:** hint content was checked for UI behaviour only, not against the ELF spec.

## Summary by severity

| Severity | Count | IDs |
|---|---|---|
| P0 (blocking) | 0 | — |
| P1 (serious) | 4 | UI-2-01 … UI-2-04 |
| P2 (polish) | 14 | UI-2-05 … UI-2-18 (incl. 2 regressions: UI-1-12, UI-1-02) |
| **Total** | **18** | |

## Round 2 — fix results (2026-11-29)

All 18 findings were fixed in source and re-driven in a real browser at 1038px
and 420px where the finding named a viewport. Proof images are in
`build/ui-audit-round-2-fixed/` (gitignored). Server rebuilt to
`build/underlayer-ui-r2.exe` and restarted on port 9200 with the disposable
`build/ui-verify.db`; static ELF pages regenerated (25 pages, 25 journey-injected).
Nothing was committed and nothing was pushed.

| ID | Disposition | Files changed | Screenshot proof | Gate / browser evidence |
|---|---|---|---|---|
| UI-2-01 | FIXED | `web/src/handlers_settings_api.ch`, `web/src/pages_settings.ch` | `03-settings-saved.png` | `GET/PUT /api/user/settings` and `/api/user/learning-preferences` now 200 with the cookie (`/api/auth/me` 200); theme `dark` and goal `20` survive reload; inline "Settings saved." / "Preferences saved."; zero `alert()` calls; 401 branch reworded. `security_check` 73/73 |
| UI-2-02 | FIXED | `web/src/pages_today.ch` | `04-today-plan.png`, `04-today-done.png` | Plan row is `<a href="/courses/elf/lessons/bytes">Learn bytes</a>` with a "Mark done" control; progress "1 of 1 steps done."; "Saved for today: Learn bytes." recap. `discovery_check` 0 failures |
| UI-2-03 | FIXED | `web/src/dashboard_assets.ch`, `web/src/handlers_dashboard.ch`, `content/src/lesson_nav_css.ch` | `04-mobile-dashboard.png` | 420px: `scrollWidth === innerWidth === 420`, four stat tiles present, "Review due" visible; brand and identity separated (brand x16 w91, identity x189). `theme_check` 56/56 |
| UI-2-04 | FIXED | `content/src/lesson_engagement_css.ch`, `content/src/lesson_tools_css.ch`, `content/src/journey_shell.ch` | `13-deep-dive-desktop.png`, `15-deep-dive-final.png`, `13-deep-dive-mobile.png` | Deep dive: `.ul-progress` and `.ul-tools` both `rgb(9,9,11)`, no white/light bar in the top 700px, no overflow at 420px. `theme_check` 56/56 |
| UI-2-05 | FIXED | `web/src/pages_onboarding.ch`, `web/src/pages_onboarding_js.ch` | `08-onboarding-diagnostic.png` | Subtitle reads "6 questions…" and `#ob-diagnostic` has exactly 6 `.ob-q`; count derived from the fetched list, not hard-coded. |
| UI-2-06 | FIXED | `web/src/pages_onboarding.ch`, `web/src/pages_onboarding_js.ch` | `08-onboarding-choice.png` | Continue disabled on steps 1–3 until a choice is clicked; clicking while disabled does not advance; diagnostic keeps its own disabled gate. |
| UI-2-07 | FIXED | `content/src/journey_actions.ch`, `content/src/journey_shell.ch` | `11-lesson-quiz-correct.png` | Wrong answer neutral `rgb(250,250,250)`; correct answer success green `rgb(33,196,93)`; correct option tinted green; journey action feedback text cleared (empty) after correction. `quiz_parity_check` 332/332 |
| UI-2-08 | FIXED | `content/src/lesson_controls_js.ch`, `content/src/journey_shell.ch` | `11-lesson-feedback-yes.png` | Clicking Yes: `Thanks!` visible (`display: block`), buttons disabled, row `aria-live="polite"`; delegated click survives journey unit staging. |
| UI-2-09 | FIXED | `web/src/handlers_exercises.ch`, `content/src/exercise_ui_js.ch` | `13-hint-reveal.png`, `12-hint-ladder-byte.png` | Endpoint now returns `max_level` + verified `answer` (additive JSON); one-hint bank shows one rung "Hint shown" and "Reveal the answer" gives `Answer: 256`. `quiz_parity_check` 332/332 |
| UI-2-10 | FIXED | `web/src/pages_search.ch`, `tools/discovery_check.py` | `07-search-combined.png`, `07-search-page99.png` | "Found 2 results for byte in elf / beginner, from 336 concepts." (one fraction); `?page=99` shows the empty state with a page-1 link, zero results and zero paginator links. `discovery_check` 0 failures + 7 negative plants rejected |
| UI-2-11 | FIXED (environment-limited: real account CSP still refuses localhost) | `content/src/embedded_auth.ch` | `14-signin-fallback.png`, `15-signin-retry-final.png` | Placeholder "Opening the account page..." and hidden frame at t=0; fallback in ~3.8s (was ~10s); Retry shows "Retrying sign-in..." and returns to the fallback after the bounded wait. External embed/Paddle not verified locally. |
| UI-2-12 | FIXED (copy option from finder) | `web/src/pages_help.ch` | `18-help.png` | Copy now "Open Sign in, then select Create account…" and "Sign in" is a real `<a href="/sign-in">`; guide nav stays intentionally minimal. |
| UI-2-13 | FIXED | `web/src/pages_settings.ch`, `content/src/lesson_controls_js.ch`, `content/src/journey_shell.ch`, `content/src/exercise_ui_build.ch` | `03-settings-saved.png`, `15-deep-dive-final.png` | All 24 settings labels programmatically associated; all 7 a11y buttons compute to 12px; `.exercise-input`/`.fill-blank` inputs get `aria-label`; exercise questions are now `<h3>` (0 stray `<h4>`). `theme_check` 56/56 |
| UI-2-14 | FIXED | `web/src/home_assets.ch` | `17-anon-home.png` | Anonymous home: heading "Start here", CTA "Start the first lesson", card "Open the first lesson"; Continue copy only for a resolved session with saved progress. |
| UI-2-15 | FIXED | `web/src/handlers_lessons.ch`, `web/src/responses.ch` | `05-lesson-404.png` | Unknown lesson now `text/html`, styled 404 with nav, heading and three recovery links; JSON errors retained for `/api/*`. `seo_surface_check` 377/377 |
| UI-2-16 | FIXED | `web/src/handlers_public_proof.ch`, `web/src/responses.ch` | `06-private-profile.png` | Private `/u/ui_audit_2` returns 404 with the shared nav, "That record is not available…" and recovery links; no existence leak. `proof_check --seed` 0 failures |
| UI-2-17 | FIXED (regression of UI-1-12) | `web/src/pages_search.ch`, `tools/discovery_check.py` | `07-search-entity.png` | Root cause: `#html` auto-escapes, so the old manual `html_escape` double-escaped the apostrophe. Decode entities once, then let `#html` escape. DOM titles now read "Backend's Decisions"; 0 literal `&#39;` in titles/snippets. `discovery_check` asserts no `&amp;#39;` in result text, with double-encoded title/snippet negative plants and a positive control. |
| UI-2-18 | FIXED (regression of UI-1-02) | `content/src/lesson_nav_css.ch`, `web/src/responses.ch` | `05-404-signed.png`, `05-404-anon.png`, `05-404-mobile.png` | `[hidden] { display: none !important; }` in both shared nav CSS and the not-found stylesheet. Signed-in: only "UI Audit" + "Sign out"; anonymous: exactly one "Sign in"; hidden opener computes `display:none` in both states and at 420px. |

### Build / test / gate evidence (final debug build)

- Server build: `chemical.mod → build/underlayer-ui-r2.exe -bm-modules --no-cache` — exit 0.
- Static courses: `bash scripts/build_static.sh elf` — 25 pages, journey injected into 25.
- Tests: `tests/chemical.mod → build/tests-ui-r2.exe`, **138 passed, 0 failed** (no upstream flake in this run).
- `journey_quality_check.py http://localhost:9200 --all --workers 8` — 369 passed, 0 failed.
- `theme_check.py http://localhost:9200` — ALL 56 CHECKS PASSED (1 optional live-browser check skipped).
- `seo_surface_check.py http://localhost:9200` — 377 URLs consistent.
- `security_check.py --port 9200 --db build/verify-ui-r2.db` — ALL 73 CHECKS PASSED. A first run against the warm server failed only the throttle tests from leftover rate-limit state; the same binary on a freshly started server with the rate-limit rows cleared was 73/73.
- `anonymous_surface_check.py --base http://localhost:9200` — 0 failures (94 GET routes, 4/4 gated pages).
- `anonymous_write_check.py --base http://localhost:9201 --db build/probe-ui-r2.db` — 0 failures (61 non-exempt write routes) against a release-mode server (`UL_BUILD_MODE=release` + provenance) on port 9201; that server was stopped afterwards.
- `quiz_parity_check.py http://localhost:9200 --workers 8` — 332 passed, 1789/1789 options explained.
- `explanation_check.py http://localhost:9200` — 366/366 graded items traceable.
- `verify_graded_banks.py --existing` — 61 existing, 0 problem items, 0 uncovered.
- `course_landing_contract.py --base http://localhost:9200` — 35/35 parity, 0 failures.
- `specimen_link_check.py --base http://localhost:9200` — 35/35 bundles, 0 failures (served links not asserted by default — pre-existing).
- `metadata_check.py --base http://localhost:9200 --require-migrated` — 35/35, 0 failures.
- `proof_check.py --base http://localhost:9200 --seed` — 0 failures.
- `support_link_check.py --base http://localhost:9200` — 0 failures (pre-existing `/privacy` warning about no `support@wiqis.com`, out of scope).
- `discovery_check.py --base http://localhost:9200` — 0 failures; `--selftest` rejects all 7 plants (incl. the two new entity plants and the out-of-range plant) and accepts the single-encoded apostrophe positive control.

No gate assertion was disabled or weakened; the two changed assertions in
`discovery_check.py` are additive (new entity/out-of-range checks) plus a
corrected selftest truth value. `docs/verification-coverage.md` was left alone.

