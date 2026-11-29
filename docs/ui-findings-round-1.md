# Underlayer UI findings — round 1 (FINDER pass)

**Date:** 2026-11-29
**Build:** server already running at `http://localhost:9200/`, repo HEAD `c21bbd8`, disposable DB `build/ui-verify.db`, env `PUBLIC_BASE_URL=http://localhost:9200`. I did not kill or rebuild the server.
**Standard applied:** `docs/learner-first-mandate.md` (calm, one idea at a time, mistakes are learning opportunities, no gamification/streaks/leaderboards).
**Screenshots:** all evidence images are in `build/ui-audit-round-1/` (gitignored).

## How I tested

- **Viewports:** desktop 1038×799 (default browser) and mobile 420×900 via `Emulation.setDeviceMetricsOverride`. Overflow was measured with `document.documentElement.scrollWidth` vs `innerWidth` on home, courses, lesson, search, dashboard, settings and course landing — no horizontal overflow was found on any page.
- **Anonymous pages visited:** `/`, `/courses`, `/courses/elf`, `/courses/elf/lessons/bytes`, `/search?q=byte`, `/learning-path`, `/onboarding` (all steps incl. skip), `/support`, `/privacy`, `/terms`, `/help`, `/faq`, `/about`, `/no-such-page`, `/sign-in`, `/register`.
- **Interactions performed:** More dropdown (desktop), Menu button (mobile), course difficulty filters and catalog search, full 9-step journey on `bytes` (arrival → steps → finish → deep dive), one correct and one wrong quiz answer, hint button, hex-byte widget, recall gates, takeaway field, pause/resume, search pagination and filters, onboarding choice steps and skip, settings tabs (Profile/Account/Learning/Spaced repetition/Your data), profile save.
- **Signed-in account:** throwaway `ui-audit-45105@test.dev` / `AuditPass123!`, created through the app's own `/api/auth/register` endpoint from the browser context (the UI form could not be used — see UI-1-07). Signed-in pages visited: `/dashboard`, `/today`, `/settings`, `/courses/elf`, `/u/ui_audit_45105`.
- **Console errors:** I installed an early `window.onerror`/`unhandledrejection` hook with `Page.addScriptToEvaluateOnNewDocument` and reloaded `/dashboard`, the lesson and `/search?q=byte`. No JS errors were captured on those three pages. I did not exhaustively check every page.
- **CLI note:** the `press_key("Space")` helper emitted a keydown with an empty `key`, so space-key tests were unreliable; `type_text()` inserts spaces correctly and was used instead. The apparent "spaces stripped from the takeaway field" was a tool artifact, **not** reported as a defect.

## Findings

| ID | Sev | Page + viewport | Summary | Screenshot |
|---|---|---|---|---|
| **UI-1-01** | **P0** | `/dashboard`, desktop + mobile | Raw developer comment (≈20 lines of `//` notes, API paths, tool names) rendered as visible body text above all dashboard content; on mobile it fills the first two screens | `52-dashboard.png`, `59-mobile-dashboard.png` |
| **UI-1-02** | **P1** | All signed-in pages, desktop + mobile | Header still shows **"Sign in"** after authentication; no username/avatar/sign-out anywhere | `52-dashboard.png`, `52-settings.png`, `52-today.png` |
| **UI-1-03** | **P1** | `/settings`, desktop | Profile API reads only `Authorization: Bearer`, ignores the HttpOnly session cookie → profile fields render blank and Save Profile fires `alert("unauthorized")` | `52-settings.png`, `58-settings-save-unauthorized-alert.png` |
| **UI-1-04** | **P1** | Lesson step 6, desktop | "Was this helpful?" Yes/No feedback widget is near-white on white — labels invisible in the dark theme | `35-lesson-step6-wrong.png` |
| **UI-1-05** | **P1** | Lesson step 6, desktop | Quiz locks all options after the first click: answer wrong, then click the correct option — feedback still says "Not quite", no retry, no correct-option highlight | `35-lesson-step6-wrong.png`, `36-lesson-step6-right.png` |
| **UI-1-06** | **P1** | Lesson steps 2–9, desktop | Recall gates ask "In your own words, what did it mean?" but provide **no answer field** — the only control is "I'm stuck – show me", so the learner must declare being stuck to continue | `31-walk-step5.png`, `33-lesson-step5-revealed.png` |
| **UI-1-07** | **P1** | `/sign-in`, `/register`, desktop | Embedded account iframe renders a blank white card; the built-in "Sign-in is temporarily unavailable… / Retry" fallback stays hidden — no explanation, no recovery | `48-signin.png`, `49-signin-wait.png`, `51-register-local.png` |
| **UI-1-08** | P2 | `/courses`, desktop + mobile | "Beginner" filter returns **0 of 35** courses with no empty state (Intermediate 10, Advanced 25); top summary still says "35 of 35 courses, 336 lessons…" when the list is filtered | `09-courses-beginner-filter.png`, `11-courses-search-none.png` |
| **UI-1-09** | P2 | `/courses/elf`, desktop | "Sign in to see whether you meet these prerequisites." / "Sign in to see whether this course is open to you." are **plain text, not links**, and still shown when signed in; "Read these first, in this order" is immediately followed by "This course declares no prerequisites — you can start anywhere" | `17-course-elf-landing.png`, `18-course-elf-before-start.png`, `52-course-progress.png` |
| **UI-1-10** | P2 | `/courses/elf`, desktop | Learner-facing "Limits:" pill dumps semicolon-joined internal notes and a repo path (`docs/verification-coverage.md`); "Start learning" is a faint underlined link beside a prominent "Download this course" button | `17-course-elf-landing.png` |
| **UI-1-11** | P2 | `/search?q=byte`, desktop | Filter labels are laid out inline, so "Course"/"Module"/"Difficulty" appear to label the *preceding* field; the main query input has only a placeholder (its label is visually hidden); blue Search button clashes with the orange primary-button system | `42-search-byte-desktop.png` |
| **UI-1-12** | P2 | `/search?q=byte`, desktop | Result snippets show literal HTML entities, e.g. `The Machine&#39;s Privileged Side, as an Inventory` | `45-search-byte-bottom.png` |
| **UI-1-13** | P2 | `/help`, desktop | Copy says "Click **Register** in the top navigation to create a free account" — no Register control exists in any nav (only "Sign in") | `48-help.png` |
| **UI-1-14** | P2 | `/learning-path`, desktop | "These three links open the same **33-course** index, filtered" while `/courses` and the same page report **35 courses** | `43-learning-path-desktop.png` |
| **UI-1-15** | P2 | `/settings` → Learning, desktop | "Show Streaks / Show Leaderboards / Show Achievements" toggles exist (off by default) and a 15-min "Break Reminder" — conflicts with the learner-first mandate; checkboxes float ~400px right of their labels and labels are not clickable | `56-settings-learning-gamification.png` |
| **UI-1-16** | P2 | `/dashboard`, desktop | Signed-in user is told "Sign in, then open a lesson…" and "Sign in to see the questions you have got wrong."; empty state shows `0% learned`, `0.000% understanding`, `0.000% coverage` | `53-dashboard-mid.png`, `54-dashboard-bottom.png` |
| **UI-1-17** | P2 | Lesson arrival, desktop | No visible/heading-level lesson title for screen readers; the "In this step you will be able to…" objective is rendered in alert-red, reading like an error | `21-lesson-bytes-top.png` |
| **UI-1-18** | P2 | `/`, desktop + mobile | Anonymous visitor sees "YOUR NEXT LESSON" (implies personal progress); support strip sits between nav and hero and there is no footer | `01-home-desktop.png`, `12-home-mobile-top.png` |
| **UI-1-19** | P2 | Lesson finish, desktop | "What you can now do" recap copies the step objective verbatim ("Complete the code: A byte has 8 bits…") instead of a one-sentence capability | `40-lesson-finish.png` |

## Detail

### UI-1-01 — P0 — developer comments emitted as dashboard body text
**Evidence:** `/dashboard` shows, directly under "Where you are, and what to do next", a long paragraph beginning `// THE PAGE'S ACTUAL ANSWER, ABOVE THE EVIDENCE FOR IT. // // This dashboard's subtitle has always said… /api/weaknesses… tools/integration_holes.py … See web/src/next_step.ch … it ships \`hidden\` and stays hidden when there is nothing to say.` A second block (`// 5.1.20: the two recommendation endpoints existed with no // consumer anywhere in the UI…`) appears above "A suggested next step". On mobile these two blocks push all real content far below the fold.
**Repro:** register/sign in → visit `/dashboard` at 1038px, then 420px.
**Cause / fix direction:** `web/src/handlers_dashboard.ch:104-126` and the equivalent block before the recommendation panel sit **inside** a `#html { }` macro; `//` is not a comment there and is emitted as text. Move the notes to Chemical comments *outside* the `#html` block (or use real `<!-- -->` HTML comments) and delete internal API/tool/path references from learner-facing output.

### UI-1-02 — P1 — signed-in state invisible in the header
**Evidence:** with a valid local session (`/api/auth/me` returns the throwaway learner) every page header — Dashboard, Today, Settings, course landing — still renders orange **"Sign in"** at top right. No avatar, name, account menu or Sign out is reachable.
**Repro:** create session → visit any of the above pages.
**Fix direction:** shared nav renderer (`render_nav_bar` / the nav partial used by `deliver_with_learner`) must branch on the resolved learner and render a profile/avatar + sign-out; keep "Sign in" only for anonymous requests.

### UI-1-03 — P1 — profile API ignores the session cookie; save fails with alert
**Evidence:** `/settings` Profile fields (`#display_name`, `#username`, `#bio` …) are all empty even though `/api/auth/me` returns `display_name: "UI Audit"`. `GET /api/user/profile` and `PUT /api/user/profile` from the same browser context both return `401 {"error":"unauthorized"}`. Clicking **Save Profile** freezes the page with a browser `alert("unauthorized")`; no data is saved.
**Repro:** signed in → `/settings` → fill Display Name/Username → Save Profile → dismiss alert → `/api/auth/me` unchanged.
**Cause / fix direction:** `web/src/handlers_profiles.ch:8-24` `get_learner_id_from_token()` reads **only** the `Authorization: Bearer` header. Reuse the shared `resolve_session_token` in `web/src/handlers_auth.ch:82-98`, which prefers Bearer but falls back to the HttpOnly cookie. Separately, replace `alert(data.error || …)` in `web/src/pages_settings.ch:401,402,418,419,436,437` with inline `role="status"`/`role="alert"` form messages (map 401 to "Session expired — please sign in again").

### UI-1-04 — P1 — white-on-white quiz feedback widget
**Evidence:** after answering the step-6 quiz the "Was this helpful?" bar is a bright white rounded strip; its Yes and No buttons have white borders and white text on white backgrounds — the labels are invisible. Computed styles: `.feedback-rating { background: rgb(249,250,251); color: rgb(250,250,250) }`, `.feedback-btn { background: rgb(255,255,255); color: rgb(255,255,255) }`.
**Repro:** `/courses/elf/lessons/bytes` → Start the journey → walk to step 6 → click any quiz option.
**Fix direction:** add dark-theme tokens for `.feedback-rating`, `.feedback-btn`, `.feedback-thanks` in the journey shell CSS (`content/src/journey_shell.ch` styles / shared lesson controls CSS), using `hsl(var(--card))` / `hsl(var(--foreground))` like the rest of the journey.

### UI-1-05 — P1 — wrong quiz answer cannot be corrected
**Evidence:** click "32" → feedback "Not quite. 0x41 is 4*16 + 1 = 65…" and option `32` gets class `wrong`. Then click the correct "65" → nothing changes: feedback remains "Not quite…", `65` never gets `correct`, all options are disabled. Source confirms `checkQuiz` in `content/src/bytes.ch:351-367` disables every option on the first click, with no retry path. This contradicts "mistakes are learning opportunities": the learner ends the step with a wrong answer and no visible correction.
**Repro:** as UI-1-04, click "32" then "65".
**Fix direction:** keep options enabled (or provide an explicit "Try again"), and after a wrong answer highlight the correct option alongside the explanation; do not leave the learner on a permanent red "Not quite".

### UI-1-06 — P1 — recall gate has no way to answer
**Evidence:** step 5 shows two prompts — "You saw: 7f 45 4c 46 … In your own words, what did it mean?" and "From earlier: You saw: A byte is 8 bits. In your own words, what did it mean?" — each with only an `I'm stuck - show me` button and a hidden answer `<p>`. No textarea/input exists; Continue stays disabled until **both** reveal buttons are clicked. The same pattern repeats on steps 2–9. The mandate says "I'm stuck – show me reveals the answer **and lets the learner continue**", implying a normal answer path.
**Repro:** walk to step 5 of `bytes`, observe Continue disabled, click both reveals, Continue enables.
**Fix direction:** in `content/src/journey_actions.ch` / `journey_shell.ch`, add a small text input (or "I had it" self-attestation) to `.journey-retrieve` and let either a submitted answer or the reveal satisfy the gate; keep feedback non-judgemental.

### UI-1-07 — P1 — sign-in/register embed is a blank panel with no fallback
**Evidence:** `/sign-in` and `/register` show the Wiqis brand, an empty white 600px card (`<iframe src="https://account.wiqis.com/login?next=close">`) and the footer line — no form, no error. A hidden template `#ul-auth-fallback-template` containing "Sign-in is temporarily unavailable — you can keep learning; progress is saved on this device." and a Retry button never becomes visible, even after waiting. The account service responds `200`, but its CSP is `frame-ancestors 'self' https://*.wiqis.com`, so `http://localhost:9200` cannot embed it.
**Repro:** open `/sign-in` on the local build and wait 10s.
**Fix direction:** activate the fallback on iframe load failure / probe timeout (`window.__ulAuthProbe` callback) and style the iframe wrapper so a blocked frame never appears as a blank white card. For local verification, allow the intended dev origin(s) in the account service CSP — production `*.wiqis.com` embedding should be re-verified separately.

### UI-1-08 — P2 — dead "Beginner" filter and stale catalog counts
**Evidence:** `/courses` → click Beginner → "0 of 35 courses", empty grid, no explanation; Intermediate → 10; Advanced → 25; All → 35. The header always reads "35 of 35 courses, 336 lessons, 7204 minutes in this view" regardless of the filter. Search with no matches also shows "0 of 35 courses" with no empty state. Meanwhile lesson pages label `bytes` as "beginner", so the zero is a data inconsistency, not an empty catalog.
**Fix direction:** reconcile manifest difficulty tags with the filter vocabulary (or remove the Beginner option); add an explicit empty state ("No courses match — clear the filter"); make the summary line reflect the filtered set.

### UI-1-09 — P2 — sign-in prompts with no link, contradictory prerequisite copy
**Evidence:** "Sign in to see whether you meet these prerequisites." and "Sign in to see whether this course is open to you." render as plain `<p>` text in the "Before you start" card, and still appear after signing in. Immediately above them: "Read these first, in this order…" then "This course declares no prerequisites — you can start anywhere."
**Fix direction:** render those lines only for anonymous users and make "Sign in" an actual link to `/sign-in`; drop the "Read these first" heading when the course declares no prerequisites.

### UI-1-10 — P2 — internal notes shown as the "Limits" pill
**Evidence:** under the ELF metadata: `Limits: No new byte, offset or format claim was authored for this bundle.; SHA-256 proves copy integrity only, not that the lesson prose is correct.; Generated specimens absent from six blocked courses are documented in docs/verification-coverage.md.` Also two competing CTAs: filled orange "Download this course" and a low-contrast underlined "Start learning".
**Fix direction:** replace raw manifest `limits` join with a short learner-facing statement (or a "Verification notes" disclosure); give "Start learning" equal button styling and make it the primary CTA.

### UI-1-11 — P2 — ambiguous search form labeling
**Evidence:** the query field shows only placeholder text (`relro, cmpxchg…`); its `<label>Search concepts</label>` is `visually-hidden`. Subsequent labels are inline: visually the row reads `[query] Course [course] Module [module] Difficulty [difficulty select]`, so "Course" appears to label the query box. The blue `#4f7df3` submit button is unlike the orange primary buttons used everywhere else.
**Fix direction:** show a visible "Search concepts" label; stack each label above its control (block/grid) in the `.search-form` CSS; use the shared primary-button class/token.

### UI-1-12 — P2 — unrendered HTML entity in search snippets
**Evidence:** result snippet reads `The Machine&#39;s Privileged Side, as an Inventory`, with the entity printed literally rather than as an apostrophe.
**Fix direction:** decode entities (or escape once at the correct boundary) when the search backend builds `result-snippet` text in the search handler/template.

### UI-1-13 — P2 — help points to a non-existent Register control
**Evidence:** `/help` → Getting Started → Creating an Account: "Click Register in the top navigation to create a free account." Top navigation contains only "Sign in"; the More menu has no Register entry.
**Fix direction:** update the copy to describe the actual flow ("Choose Sign in, then Create account") or add the missing Register link.

### UI-1-14 — P2 — inconsistent course count on the path page
**Evidence:** `/learning-path` says "35 courses | 336 lessons | one ordered route" at the top, then "Short on time? These three links open the same **33-course** index, filtered".
**Fix direction:** derive the number from the catalog instead of hard-coding 33.

### UI-1-15 — P2 — gamification controls and detached checkboxes in Settings
**Evidence:** Settings → Learning offers "Show Streaks", "Show Leaderboards", "Show Achievements" (all unchecked) and a "Break Reminder (minutes): 15" — the mandate forbids gamification and pressure timers. The three checkboxes render around x≈785 while their labels are at x≈380, with no visible association and no label click target.
**Fix direction:** remove/hide those three toggles (or justify them as explicitly off-by-default accessibility options); wrap each checkbox in its `<label>` and align it adjacent to the text.

### UI-1-16 — P2 — stale "sign in" copy and meaningless zero scores on the dashboard
**Evidence:** while signed in, two sections say "Sign in, then open a lesson…" and "Sign in to see the questions you have got wrong."; the empty state prominently shows "0% learned", "0.000% understanding", "0.000% coverage" and three empty bars.
**Fix direction:** branch that copy on auth state; suppress mastery/depth/breadth scores until at least one concept has been read, and avoid three-decimal percentages.

### UI-1-17 — P2 — arrival screen has no heading and uses error colour for the objective
**Evidence:** `/courses/elf/lessons/bytes` arrival card starts with plain text "In this step you will be able to explain: …", rendered in the same red-orange used for errors, and there is no `<h1>`/heading in the main content (AX tree has no heading). The lesson title appears only in `<title>`.
**Fix direction:** add a visually appropriate `<h1>` ("Bytes and Binary") and render the objective in neutral foreground text, reserving red/orange for feedback.

### UI-1-18 — P2 — anonymous home implies personal progress; support strip oddly placed
**Evidence:** with no account/session the home page shows the heading "YOUR NEXT LESSON" and a course card; "Need help? Contact support or email…" sits as a strip between the nav and the hero, and the page has no footer.
**Fix direction:** use "Start here" / "Your first lesson" for anonymous visitors; move the support line to the footer or a help menu.

### UI-1-19 — P2 — finish recap is not a capability statement
**Evidence:** the finish card "What you can now do" contains the step objective verbatim: "Complete the code: A byte has 8 bits, and can represent values from 0 to 255."
**Fix direction:** store a short "now you can …" sentence per lesson (or derive it from the final unit) instead of echoing the objective.

## Not verified / needs sign-in or external service

- **Real Paddle checkout / paid course entitlement:** server reports `paid_gating_enabled: "off"`; no paid course or entitlement was exercised.
- **Real Google / passkey sign-in:** the account iframe is CSP-blocked on localhost, so no third-party sign-in flow could be driven. The live `*.wiqis.com` embed was not verified here.
- **UI registration form:** could not be used (blank embed); the throwaway account was created via the app's own `/api/auth/register` endpoint from the browser, and that is how the cookie session was obtained.
- **`/u/<username>` public proof:** could not be produced. Registration stores an empty username and the profile update is blocked by UI-1-03; `/u/ui_audit_45105` returned a bare "Not found" page. Needs a re-test after the profile API fix.
- **Console errors:** an early error hook found none on `/dashboard`, the lesson and `/search?q=byte`; other pages were not checked with the hook.
- **Deep-dive technical accuracy:** I confirmed the deep-dive expander restores the full lesson (≈5949px) and the "Return to guided journey" control, but did not audit the technical content.
- **Android client:** out of scope for this pass.

## Summary by severity

| Severity | Count | IDs |
|---|---|---|
| P0 (blocking) | 1 | UI-1-01 |
| P1 (serious) | 6 | UI-1-02 … UI-1-07 |
| P2 (polish) | 12 | UI-1-08 … UI-1-19 |
| **Total** | **19** | |

## Round 1 — fix results (2026-11-29)

All 19 findings were addressed in source; UI-1-07 is **environment-limited** (the
account service's `frame-ancestors` CSP refuses `http://localhost` embedding), so
the in-repo fallback is what was verified — no real sign-in ceremony was claimed.
Proof images are in `build/ui-audit-round-1-fixed/` (gitignored).

| ID | Disposition | Source files changed | Screenshot proof | Gate evidence |
|---|---|---|---|---|
| UI-1-01 | FIXED | `web/src/handlers_dashboard.ch` | `01-dashboard.png`, `16-mobile-dashboard.png` | journey 369/369; seo 377/377 |
| UI-1-02 | FIXED | `content/src/lesson_identity.ch`, `content/src/lesson_nav.ch` | `01-dashboard.png` | nav identity shows `UI Audit` + Sign out, opener hidden; anon-surface 0 failures |
| UI-1-03 | FIXED | `web/src/handlers_profiles.ch`, `web/src/pages_settings.ch` | `03-settings.png`, `03-settings-saved.png` | security 73/73; inline `role="status"` save, no alert |
| UI-1-04 | FIXED | `content/src/journey_shell.ch` | `05-quiz-wrong.png` | computed `.feedback-rating` = `rgb(9,9,11)` / `rgb(250,250,250)`; theme 56/56 |
| UI-1-05 | FIXED | `content/src/journey_actions.ch`, `content/src/journey_shell.ch` | `05-quiz-wrong.png`, `05-quiz-right.png` | quiz parity 332/332, 1789/1789 explained; options stay enabled, correct option highlighted |
| UI-1-06 | FIXED | `content/src/journey_shell.ch`, `content/src/journey_actions.ch`, `content/src/journey_pacing.ch` | `06-recall-gate.png`, `06-recall-answered.png` | journey 369/369; text answer enables Continue without declaring "stuck" |
| UI-1-07 | FIXED (environment-limited: fallback verified) | `content/src/embedded_auth.ch` | `07-signin-fallback.png` | fallback panel + Retry appears after bounded wait; no real account sign-in was driven locally |
| UI-1-08 | FIXED | `web/src/pages_courses.ch`, `web/src/courses_index_assets.ch` | `08-courses-filtered.png`, `08-courses-empty.png`, `08-mobile-courses.png` | discovery 0 failures; filtered count/tally and empty state verified |
| UI-1-09 | FIXED | `content/src/course_landing.ch` | `09-course-landing.png`, `09-course-landing-signed.png` | landing contract 35/35; sign-in line is a link, hidden when signed in, no contradiction |
| UI-1-10 | FIXED | `content/src/course_landing.ch` | `09-course-landing.png` | metadata 35/35; neutral verification copy, filled primary Start button |
| UI-1-11 | FIXED | `web/src/pages_search.ch`, `web/src/search_assets.ch` | `11-search-form.png` | discovery 0 failures; visible label, stacked fields, `rgb(255,88,51)` button |
| UI-1-12 | FIXED | `web/src/pages_search.ch` | `11-search-form.png` | discovery 0 failures; snippet shows the apostrophe, not `&#39;` |
| UI-1-13 | FIXED | `web/src/pages_help.ch` | `13-help.png` | text verified in served HTML |
| UI-1-14 | FIXED | `web/src/pages_path.ch` | `14-learning-path.png` | count derived from manifest list (35, not 33) |
| UI-1-15 | FIXED | `web/src/pages_settings.ch` | `03-settings.png` | gamification toggles and break timer removed; checkbox width `auto` |
| UI-1-16 | FIXED | `web/src/handlers_dashboard.ch`, `web/src/dashboard_assets.ch` | `01-dashboard.png`, `16-mobile-dashboard.png` | no stale sign-in copy; zero-score bars replaced by a note until a concept is read |
| UI-1-17 | FIXED | `content/src/journey_shell.ch`, `content/src/journey_runtime.ch` | `17-lesson-arrival.png` | `<h1>Bytes and Binary</h1>` present; objective uses foreground token |
| UI-1-18 | FIXED | `web/src/handlers_home.ch`, `web/src/home_assets.ch`, `web/src/pages_support.ch` | `18-home-footer.png`, `18-mobile-home.png` | anonymous heading "Start here"; single support link moved after `<main>` |
| UI-1-19 | FIXED | `content/src/journey_pedagogy.ch` | `19-lesson-finish.png` | recap reads "You can now explain: A byte has 8 bits, and can represent values from 0 to 255." |

### Build / test / gate evidence (final debug build)

- Server build: `chemical.mod → build/underlayer-ui-fixed.exe -bm-modules --no-cache` — exit 0.
- Static courses: `bash scripts/build_static.sh elf` — 25 pages, journey injected into 25.
- Tests: `tests/chemical.mod → build/tests-ui-fixed.exe`, run → **138 passed, 0 failed**
  (an intermediate run showed 137/138; a clean re-run was green; later rebuild attempts
  hit an unrelated upstream `page/shared_assets.ch::println` symbol-resolution flake).
- `journey_quality_check.py --all --workers 8` — 369 passed, 0 failed
  (first post-change run with `--workers 8` hit a transient `RemoteDisconnected`;
  `--workers 4` and a later run were green).
- `theme_check.py` — ALL 56 CHECKS PASSED (1 optional live-browser check skipped).
- `seo_surface_check.py` — 377 URLs consistent.
- `security_check.py --port 9200 --db build/verify-ui.db` — ALL 73 CHECKS PASSED.
  (A rerun on a *warm* server failed one throttle test from leftover rate-limit state;
  a fresh server with the same source was 73/73.)
- `anonymous_surface_check.py` — 0 failures (94 GET routes, 4/4 gated pages).
- `anonymous_write_check.py` — 0 failures (61 non-exempt write routes), run against a
  release-mode server (`UL_BUILD_MODE=release` + provenance) on port 9201 with
  `build/probe-ui-anon.db`.
- `quiz_parity_check.py --workers 8` — 332 passed, 1789/1789 options explained.
- `explanation_check.py` — 366/366 graded items traceable.
- `verify_graded_banks.py` — 61 existing, 0 problem items, 0 uncovered.
- `course_landing_contract.py` — 35/35 parity, 0 failures.
- `specimen_link_check.py` — 35/35 bundles, 0 failures (served links not asserted by default).
- `metadata_check.py --require-migrated` — 35/35 disk, API and landing, 0 failures.
- `proof_check.py --seed` — 0 failures.
- `support_link_check.py` — 0 failures (pre-existing `/privacy` warning, not in scope).
- `discovery_check.py` — 0 failures.

No gate assertion was disabled or weakened. No commits were made and nothing was pushed.
