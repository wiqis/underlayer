# Underlayer UI findings — round 5 (FINDER pass, end-to-end learner journeys)

**Date:** 2026-11-30
**Build:** server already running at `http://localhost:9200/`, repo HEAD `1c17037` (r4 binary, regenerated static pages). I did not kill, rebuild or redeploy the server. Work tree was clean at start; the only tracked file I added is this report. Screenshots are in `build/ui-audit-round-5/` (gitignored).
**Standards applied:** `docs/learner-first-mandate.md`, `docs/ui-ux-design.md`.
**Constraint:** no source edits, no commit, no push.

## How I tested

- **Fresh learner:** registered `ui-audit-r5@test.dev` / `AuditPass123!` (name "Round Five") through the app's own `/api/auth/register` from browser JS; a second fresh learner `ui-audit-r5b@test.dev` with zero due cards was registered for the zero-due regression check. Signed in via `/api/auth/login` (HttpOnly cookie; the real account embed is CSP-blocked on localhost). I also restored the pre-existing `ui-audit-45105@test.dev` session where a regression needed it.
- **Journeys driven end to end:** onboarding with real choices (career / "written parsers" / 45 minutes / all 6 diagnostic answers correct) → assigned first lesson → full 9-step guided journey (typed takeaways, both recall gates per step, two quizzes with wrong→correct, finish); a second full `bytes` journey; bookmark + note creation from the lesson deep dive, then both pages, edit on `/notes`, delete from the lesson, and lesson reload to confirm saved state; `/study-plans` creation → `/today` → per-item Mark done → Done for today → reload; Settings Profile save → `/u/<username>` public → private/public toggle and the private 404; a real 4-card review session (Again / Hard / Good / Easy → summary → dashboard/today).
- **Review setup:** the normal lesson quiz path cannot create review items for a cookie-only session (same bearer guard as UI-5-01), so I created four items with the app's own `/api/review/submit` endpoint (cookie session) and, because "Again" schedules a card for tomorrow and the due filter also checks FSRS retrievability, aged `last_review`/`next_review` on **those four rows only** in the disposable `build/ui-verify.db`. `/api/review/due` then reported 4 real items and the review UI was driven from the page, not by calling the rating API.
- **Viewports:** 1038×799 desktop, 420×900 mobile, **768×900 and 1024×900** (intermediate widths new to this round), and 519×400 @ dpr 2 (emulated 200% zoom). I measured `document.documentElement.scrollWidth` vs `innerWidth` and looked for any visible element whose box left/right fell outside the viewport on home, courses, course landing, lesson, dashboard, settings, today, search, review, 404, study-plans and notes at all four widths. No *page* overflowed; the open More menu has an internal horizontal scrollbar (UI-5-10).
- **Copy scan:** visible `innerText` of 32 URLs scanned for `undefined`, `NaN`, `null`, `%%`, `&#39;`, `&amp;`, lorem/TODO, internal `docs/` and `/api/` paths, "Sign in" while signed in, and pressure phrases. No stale-token or developer-path text was found; the only literal "Sign in" instances were real links on `/sign-in`, `/register` and the guide copy.
- **Accessibility:** keyboard Tab traversal with CDP on `/review` (pre-session and in-session) recording `activeElement` and computed focus ring; label/aria association scan of every visible input, textarea and select on six pages; `aria-live`/`role=status` inventory; WCAG contrast calculation from computed colors on seven pages in both themes; 200% zoom on lesson, settings, dashboard and today; focused-element visibility.
- **Regressions:** one assertion each from the r1–r4 fix tables — theme toggle + reload, styled binread paywall, front description/"1 module"/manifest, progress single `%`, notification pill gap, zero-due review, FSRS export→import round trip, Today persistence, colour-blind active button, deep-dive quiz wrong→correct and helpful "Thanks!", guide-page identity, lesson/private-profile/404 styled states, offline identity + indicator, and a manual invocation of the lesson progress reporter.
- **Techniques:** AX/box-model queries via CDP, computed styles, real and programmatic clicks, `fetch` probes of the app's own APIs, and a screenshot per finding.

## Findings — severity sorted

| ID | Sev | Page + viewport | Summary | Screenshot |
|---|---|---|---|---|
| **UI-5-01** | **P1** | Lesson → dashboard / progress / course landing, all viewports | A signed-in cookie learner completes full guided lessons but **no progress is recorded**: API progress stays at 0, course landing reads "0 of 24 read", and the lesson progress reporter says "Sign in to record your progress" while the nav shows the learner's name | `b1-dashboard.png`, `b1-progress.png`, `b5-lesson-signin-pill.png`, `a15-lesson-finish.png` |
| **UI-5-02** | **P1** | `/onboarding` → assigned first lesson, desktop | With real advanced choices and all diagnostic answers correct, onboarding assigns **"Relocation Types"** as "Your first lesson" but describes it with the *bytes* blurb; the lesson itself is "18 min · intermediate · Continues from Relocation Entries" | `a8-onb-final.png`, `a9-assigned-lesson-arrival.png` |
| **UI-5-03** | **P1** | `/review` with 4 due items, desktop | Real review cards have **no question and no answer**: API `front`/`back` are empty and the card shows only "BYTES / Think about what you know about this concept, then rate your recall." The learner is asked to rate recall against nothing; there is no Show Answer step | `f4-review-due-populated.png`, `f5-review-card.png`, `f6-review-after-again.png` |
| **UI-5-04** | **P1** | `/study-plans` → `/today`, desktop | A session created in the Study Planner ("Monday, Nov 30, 2026 · 9:00 AM · 25 min", status `planned`) **never appears on `/today`**, which says "Nothing planned yet". Two unrelated plan systems with no cross-link and no way to complete the planner session | `d2-study-plan-created.png`, `d3-today-with-plan.png` |
| **UI-5-05** | **P1** | Dashboard / review / progress / course landing, desktop | After the same review session the due count reads **4** on `/dashboard` and the course landing, **1** on `/review` and `/api/review/due`, and **0** in `/progress` "Review Queue → Due" — identical labels, three different answers | `f8-dashboard-after-review.png`, `f9-review-after-session.png`, `29-courses-elf-coherence.png` |
| **UI-5-06** | **P1** | `/today`, desktop | Rebuilding the day after "Done for today" immediately marks the **new** plan complete: progress reads "0 of 5 steps done." while the button is disabled, says "Saved for today" and the old/new recap announces the plan as finished | `30-today-duplicated-copy.png`, `31-today-rebuild-stale-recap.png` |
| **UI-5-07** | **P2** | Dashboard and lesson deep dive, both themes | Invisible text: next-step rank badges compute to `rgb(252,250,248)` on `rgb(244,244,245)` in Light (1.06:1) and `rgb(9,9,11)` on `rgb(39,39,42)` in Dark (1.34:1); deep-dive table-of-contents links are `rgb(55,65,81)` on the dark page (1.93:1) | `14-dashboard-rank-contrast.png`, `15b-deepdive-toc.png` |
| **UI-5-08** | **P2** | `/review` in session and lesson finish, desktop | The previous rating's feedback leaks into the next card ("No worries - we will come back to this one soon." shown on a *Hard* rating of a different concept), and "Noted. Carry that idea into the next step." is still displayed on the finish card although there is no next step | `f6-review-after-again.png`, `f7-review-summary.png`, `28-bytes-finish.png` |
| **UI-5-09** | **P2** | `/dashboard`, desktop + 768px | Pressure/guilt copy contradicts the mandate: "You have got this wrong. Reading it once more … is worth more than starting something new." is repeated for three concepts even after Good/Easy ratings, and step 1 says "forgetting it again costs more than the new lesson was worth" | `02-dashboard-768.png`, `f8-dashboard-after-review.png` |
| **UI-5-10** | **P2** | Open Menu + More, 420px and 768px | Expanding "More" inside the mobile nav creates an **internal horizontal scrollbar**: panel `scrollWidth` 411 vs `clientWidth` 405 at 420px, 759 vs 753 at 768px; submenu `scrollWidth` 369 vs 346 at 768px | `13-more-open-420.png`, `08c-more-open-768.png` |
| **UI-5-11** | **P2** | Dashboard links, nav badges, onboarding final, desktop | Visual-system drift (regression of UI-4-15 / UI-3-13): dashboard `.ns-go` and nav count badges are `rgb(60,131,246)`, onboarding's brand and primary "Start learning" button are blue, where the fleet uses orange `rgb(255,88,51)` | `02-dashboard-768.png`, `08c-more-open-768.png`, `a8-onb-final.png` |
| **UI-5-12** | **P2** | All primary buttons and `/dashboard` queue badges, both themes | White text on the orange primary is **3.14:1** at 16px (below WCAG AA 4.5:1) on every page; dashboard's "Due: 4" amber badge is 1.92:1 and "New: 0" blue badge 3.52:1 | `14-dashboard-rank-contrast.png`, `21-review-zero-due.png` |
| **UI-5-13** | **P2** | `/review` in session, keyboard | The review card/prompt has **no `aria-live` region and no focus move** when a new card appears or a rating is applied; rating works from the keyboard, but a screen reader hears nothing about the card change or the rating result | `f5-review-card.png`, `f7-review-summary.png` |
| **UI-5-14** | **P2** | `/courses/elf/lessons/relocation-types` finish, desktop | "What you can now do" is an unfinished exercise prompt ending in a colon: "You can now explain: Sort the relocation types from simplest … to most complex (most work):" (regression of UI-1-19's first lesson, which still reads correctly) | `a15-lesson-finish.png`, `28-bytes-finish.png` |
| **UI-5-15** | **P2** | `/today`, desktop | After completing a plan the subtitle becomes "**Today's plan is ready. Your plan for today.**" — a duplicated sentence produced by concatenating the API message with a fixed suffix | `30-today-duplicated-copy.png`, `31-today-rebuild-stale-recap.png` |
| **UI-5-16** | **P2** | Lesson note panel, desktop | Deleting the only note from a lesson empties the list silently: `#ul-note-state` stays empty and there is no "No notes yet" line or aria-live acknowledgement, so the learner cannot tell the delete succeeded (the API does remove it) | `c7-lesson-reload-state.png` |

## Detail

### UI-5-01 — P1 — completed journeys produce no server progress for the normal cookie session
**Saw:** registered a fresh learner, completed onboarding and the full `relocation-types` journey (all 9 steps, both quizzes correct after retry), and then visited `/dashboard` (Read 0, "Courses you have opened: 0", "0 of 24 concepts read"), `/progress` ("Relocation Types — not started"), `/bookmarks` and `/notes` (empty, correctly), `/review` (0 due) and `/u/round_five_r5` (all zeros, "Counts come from this learner's own progress rows"). `/api/progress` reported `concepts_started: 0`. `/courses/elf` showed "0 of 24 read". In the lesson I invoked the page's own `window.__ulReportRead({course:'elf',concept:'relocation-types'})`: it changed the progress pill to "Sign in to record your progress" although the nav showed "Round Five / Sign out" and `/api/auth/me` was 200. `window.__ulToken()` is empty because a cookie login never writes `localStorage.session_token`.
**Repro:** register or log in via `/api/auth/login` → any lesson → complete the journey → compare `/api/progress` and `/dashboard`/`/progress`.
**Fix direction:** `content/src/lesson_engagement_js.ch:209-214` must stop returning on an empty `__ulToken()`; use `credentials:'same-origin'` and the cookie-resolving auth path used by the r2–r4 page fixes. Apply the same change to the per-lesson quiz reporters (`content/src/bytes.ch:305-318` and the identical blocks in every lesson file) and to `exercise_ui_js.ch`/`lesson_standing_js.ch`. Add a browser gate: cookie login → finish a journey → assert `/api/progress.concepts_started >= 1` and no "Sign in to record your progress" pill. This is the same anti-pattern as UI-2-01 / UI-3-03 / UI-4-02 on the highest-value path; the r4 grep sweep classified `lesson_engagement_js.ch` as a "guarded if (t)" construction and left it intact.

### UI-5-02 — P1 — onboarding's assigned "first lesson" is a late continuation with unrelated copy
**Saw:** onboarding with "I need this for my career", "I've written parsers", 45 minutes and six correct diagnostic answers finished on "Your first lesson / Relocation Types - your starting lesson. / Relocation Types / Every piece of data in a computer is stored as bytes. This is the foundation for everything that follows." Following "Start learning" reached `/courses/elf/lessons/relocation-types`, whose arrival reads "18 min | intermediate | **Continues from Relocation Entries**" and whose objective is about relocation types, not bytes. The route is at least plausible for an advanced learner; the label "first lesson" and the copied bytes description are not.
**Repro:** fresh account → `/onboarding` → choose the advanced options → answer all six questions → read the final card → open the lesson.
**Fix direction:** in `web/src/pages_onboarding.ch` / `pages_onboarding_js.ch`, render the assigned concept's own title and description (from the course manifest/concept API) instead of the hard-coded `bytes` blurb; use "Your starting lesson" rather than "Your first lesson" when the chosen lesson declares a prerequisite.

### UI-5-03 — P1 — populated review cards contain no question and no answer
**Saw:** with `/api/review/due` returning four items, every item has `"front":"","back":""`. `/review` → "Start Review" shows a card whose entire content is `BYTES` plus the generic sentence "Think about what you know about this concept, then rate your recall."; there is no "Show Answer" control, and rating Again/Hard/Good/Easy only replaces that sentence with rating feedback. After four ratings the summary is "Session finished. You reviewed 4 concepts." — but the learner never saw a fact to recall. `web/src/handlers_review.ch:540-559` inserts the first review item without setting `front` or `back`.
**Repro:** any learner with due items created through `/api/review/submit` (the only path the lesson UI can reach with a token) → `/review` → Start Review.
**Fix direction:** populate `front`/`back` when inserting the first review item (derive them the same way `repository/src/review_seed.ch:50-60` does: a question from the concept title and the verified description as the answer), render a real "Show Answer" step before the four rating buttons, and make the card prompt fall back to a meaningful question rather than a generic instruction. Add a gate that asserts a due item's `front`/`back` are non-empty before a session starts.

### UI-5-04 — P1 — Study Planner and Today are disconnected
**Saw:** `/study-plans` → created a session for `2026-11-30`, 09:00, 25 min, focus `bytes`; the page showed it with status `PLANNED` and `/api/study-plans` returned the row. `/today` still said "Nothing planned yet. Build your day to see what's due." and built its own unrelated "Learn bytes / 20 min" plan via `/api/today/plan`. `web/src/pages_today.ch:190-265` only reads `/api/today` and a `localStorage` key; it never reads `/api/study-plans`, and the planner page offers no "mark done" control.
**Repro:** signed in → `/study-plans` → add a session for today → `/today`.
**Fix direction:** make Today the single view of the learner's plan: have `/today` read today's rows from `/api/study-plans` (or have the planner write to the same `/api/today/plan` store), expose per-session completion, and link "Study planner" from the Today card. Keep the localStorage day plan only as an offline fallback, not as a second source of truth.

### UI-5-05 — P1 — contradictory due counts after one review session
**Saw:** immediately after the four-card session: `/reload /api/review/due` → `total: 1` (file-layout); `/review` → DUE 1; `/dashboard` → "Review due 4" and "Review Due Items: 4 item(s), about 4 min"; `/progress` → "Review Queue / Due 0"; `/courses/elf` → "4 due". The dashboard also kept "Look again at File Layout / Bytes and Binary / Binary Representation — You have got this wrong" for concepts just rated Good/Easy.
**Repro:** drive a populated review session, then visit the four pages in sequence.
**Fix direction:** derive every displayed due count from one server-side definition (the same FSRS-filtered count as `/api/review/due`, shared with `/api/progress.concepts_due`); label any intentionally different number ("scheduled this week", not "due"). Re-evaluate the dashboard's "wrong" rule so a later successful rating clears it.

### UI-5-06 — P1 — rebuilding Today immediately marks the new plan complete
**Saw:** after building a day plan, marking its item done and pressing "Done for today", `/today` correctly showed "1 of 1 steps done." and "Saved for today". Clicking **Build my day** again replaced the plan with five new items (four reviews and a lesson, 0 done), but the button stayed disabled and read "Saved for today", the recap still said "Saved for today: … You can open any of them again.", and `localStorage.ul_today_plan_v1_*` showed `"completed":true` with all five items `"done":false` and progress "0 of 5 steps done."
**Repro:** signed in → `/today` → Build my day → Mark done → Done for today → Build my day again.
**Fix direction:** in `web/src/pages_today.ch:211-239`, reset `completed` to `false`, clear `#today-recap` and re-enable `#today-complete` whenever a new plan replaces an old one; add a gate that rebuilds after completion and asserts the new plan starts at 0 done with an enabled completion control. This is a recurrence of UI-3-06's persistence/class of state bug.

### UI-5-07 — P2 — invisible rank and table-of-contents text
**Saw:** dashboard next-step rank circles (`.ns-rank`) compute to `rgb(252,250,248)` on `rgb(244,244,245)` in Light (1.06:1) and `rgb(9,9,11)` on `rgb(39,39,42)` in Dark (1.34:1) — the numbers 1–4 are effectively invisible in both themes. In the lesson deep dive, all ten `NAV.toc > UL.toc-list > LI > A` links ("Why This Matters", "A Simple Model", …) compute to `rgb(55,65,81)` on the dark card (1.93:1).
**Repro:** signed in → `/dashboard` in each theme; lesson → "Deep dive" → scroll to the on-this-page nav.
**Fix direction:** theme `.ns-rank` through `hsl(var(--primary-foreground))` / `hsl(var(--foreground))` against the actual token background, and move the legacy `.toc-list a` color off the fixed `rgb(55,65,81)` in the deep-dive CSS; assert ≥4.5:1 in both themes.

### UI-5-08 — P2 — stale feedback leaks between review cards and onto the finish card
**Saw:** rating Again on `bytes` left "No worries - we will come back to this one soon." on the card; the next card (`bytes` re-queued) still showed that sentence, and the following Hard rating on `binary-representation` also showed "No worries…" instead of a Hard-specific message. At lesson finish, `#ul-journey-feedback` still reads "Noted. Carry that idea into the next step." above "What you can now do" on both `bytes` and `relocation-types`.
**Repro:** review session with ≥2 cards; or complete any guided journey.
**Fix direction:** clear and re-render the card feedback element whenever a new card is shown, and derive the message from the rating actually applied; hide `#ul-journey-feedback` in `jqFinish()`.

### UI-5-09 — P2 — pressure language on the dashboard
**Saw:** "These come back on a schedule. Reading new material instead lets this go, and forgetting it again costs more than the new lesson was worth." and three copies of "You have got this wrong. Reading it once more, then doing its exercises, is worth more than starting something new." The last two refer to concepts rated Good/Easy in the review session. The mandate says "Normalize struggle", "Never punish forgetting" and forbids pressure framing.
**Repro:** signed in with any due/reviewing concepts → `/dashboard`.
**Fix direction:** rewrite `web/src/next_step.ch` / dashboard recommendation copy to neutral statements ("This concept is scheduled for review. Open it when you are ready."); drop shame/warning verbs ("wrong", "costs more", "worth more than") and drive the recommendation from the most recent rating, not a lifetime attempts>correct rule.

### UI-5-10 — P2 — horizontal scrollbar inside the open mobile menu
**Saw:** with Menu open and "More" expanded, the menu panel has `scrollWidth 411` vs `clientWidth 405` at 420px and `759` vs `753` at 768px; the nested `.nav-menu-panel` is `369` vs `346` at 768px. A visible horizontal scrollbar appears at the bottom of the drop-down, and submenu links extend to x=411/759. No *document* overflow (r3's UI-3-02 fix holds), but the control itself overflows.
**Repro:** 420px or 768px → `/dashboard` → Menu → More.
**Fix direction:** in `content/src/lesson_nav_css.ch`, set `overflow-x:hidden` on `.nav-links.nav-open`, make nested `.nav-menu-panel .nav-link` `box-sizing:border-box; width:100%; white-space:normal`, and remove the extra left indent/padding that pushes submenu links past the panel. Assert both `scrollWidth === clientWidth` with More expanded.

### UI-5-11 — P2 — blue visual-system drift (regression)
**Saw:** dashboard recommendation links (`.ns-go`) and both nav count badges are `rgb(60,131,246)`; `/onboarding`'s final card paints "Underlayer" and the primary "Start learning" button blue. The fleet primary/ring token is `rgb(255,88,51)`.
**Repro:** signed-in `/dashboard`, any page with nav badges, onboarding final step.
**Fix direction:** route `.ns-go`, `.ul-nav-badge` and onboarding's brand/primary through `hsl(var(--primary))`/the shared token stylesheet (the r4 pass touched review/progress/notifications/achievements/dashboard but missed these selectors).

### UI-5-12 — P2 — AA contrast failures on primaries and badges
**Saw:** white on `rgb(255,88,51)` primary buttons is 3.14:1 at 16px on every page scanned (e.g. "Start Review", "Build my day", "Save Profile"); dashboard "Due: 4" is `rgb(254,243,200)` on amber `rgb(245,159,10)` (1.92:1) and "New: 0" is white on blue `rgb(59,130,246)` (3.52:1). Values are the same in Light and Dark.
**Repro:** computed-style scan of visible leaf text on `/dashboard`, `/settings`, `/review`, `/today`, `/progress`, `/notes`, lesson, in both themes.
**Fix direction:** darken the orange primary (or use dark foreground on it) so normal-size text reaches 4.5:1 while keeping the brand hue; give queue badges dark text on light backgrounds (or a darker fill). Add the computed-contrast assertion to `theme_check.py`.

### UI-5-13 — P2 — review session changes are not announced
**Saw:** on `/review` the only live regions are the offline indicator and (on other pages) unrelated status nodes. `#review-card`, `#card-prompt` and the rating feedback have no `aria-live`, and after a rating `document.activeElement` stays on the rating button while the card content is replaced. Keyboard access itself is fine (all controls reachable with visible orange focus rings).
**Repro:** keyboard-only session with two due cards.
**Fix direction:** add `aria-live="polite"` to the card prompt/feedback wrapper, move focus to the card heading (or the next rating button) when a new card appears, and announce "Card 2 of 4 — <concept>" plus the scheduled result of each rating.

### UI-5-14 — P2 — relocation-types finish recap is an unfinished prompt (regression of UI-1-19)
**Saw:** "You can now explain: Sort the relocation types from simplest (least work at link time) to most complex (most work):" — a trailing colon and no capability statement. `bytes` still shows the correct r1 recap ("A byte has 8 bits, and can represent values from 0 to 255."), so this is lesson-specific derived text, not a global regression.
**Repro:** complete the full `relocation-types` journey.
**Fix direction:** in `content/src/journey_pedagogy.ch` / the lesson's pedagogy attributes, author or derive a real "now you can …" sentence; never emit a prompt that ends in `:` or the exercise instruction verbatim.

### UI-5-15 — P2 — duplicated Today subtitle
**Saw:** after "Done for today", `/api/today` returns message "Today's plan is ready" and the page renders "Today's plan is ready. Your plan for today." because `pages_today.ch:194` appends ". Your plan for today." unconditionally (the initial state reads "Ready when you are. Your plan for today.", which is tolerable but equally formulaic).
**Repro:** build a day plan → Done for today → reload.
**Fix direction:** use the API message alone, or make the suffix conditional and grammatical ("Today's plan is ready.").

### UI-5-16 — P2 — silent note deletion inside a lesson
**Saw:** after clicking Delete on the only note in `#ul-note-list`, the list is empty and `#ul-note-state` remains empty (no "Deleted." or "No notes yet"); `/api/notes` confirms the row is gone. Save shows "Saved." so the asymmetry is noticeable.
**Repro:** lesson deep dive → Note → create a note → Delete.
**Fix direction:** in `content/src/lesson_tools_js.ch`, set `#ul-note-state` to a neutral "Note deleted." with `role="status"` and render an explicit empty state in the list.

## Regressions (with original IDs)

| Original ID | What regressed / recurred | Round-5 ID |
|---|---|---|
| UI-2-01 / UI-3-03 / UI-4-02 (class) | The cookie-vs-bearer defect now blocks the core progress and review-item write paths; the r4 sweep explicitly left `lesson_engagement_js.ch` untouched as "safe" | UI-5-01 |
| UI-4-15 / UI-3-13 | Blue links/badges recur on dashboard and onboarding | UI-5-11 |
| UI-1-19 | Finish recap of `relocation-types` is an unfinished exercise prompt, though `bytes` still holds | UI-5-14 |
| UI-3-02 (class) | Open mobile menu no longer overflows the document, but its expanded More submenu overflows internally | UI-5-10 |
| UI-3-06 (class) | Today restores a persisted plan, but rebuilding after completion immediately marks the new plan complete | UI-5-06 |

Explicitly **held** on this build (one assertion each): UI-4-01 styled binread paywall with real purchase link; UI-4-02 study-plans/notes cookie reads; UI-4-03 lesson bookmark/note tools visible for cookie session (bookmark, note save/edit/delete all worked); UI-4-04 Light theme survives reload (no dark class); UI-4-05 reading-control labels; UI-4-06 zero-due Start Review disabled with no NaN/praise; UI-4-07 single `%`; UI-4-08 notification pill 8px gap; UI-4-09 `cb-pro` active and filter scoped to `.unit`; UI-4-10 `CPython's` / "1 module"; UI-4-11 manifest link present; UI-4-12 block download status; UI-4-13 neutral achievements/review copy on those pages; UI-4-14 concept picker and button mode cards; UI-4-16 runner copy. Also held: UI-3-01/02 closed-page 420px layout; UI-3-04/05 FSRS 95 + export→import round trip; UI-3-06 Today persistence; UI-3-08/09 deep-dive dark surfaces and neutral ribbon purpose; UI-3-10 settings `<h1>`/labels; UI-3-11 guide identity; UI-3-12 no unbacked share promise; UI-3-14 recall copy; UI-3-15 onboarding skip copy; UI-3-16 offline identity/indicator; UI-2-15/16 styled lesson 404 and private profile; UI-2-17/UI-1-12 search entity decoding; UI-2-18 single visible auth control on 404.

## Not verified

- **Real Wiqis account embed / Google / passkey sign-in** — the account service's `frame-ancestors` CSP refuses `http://localhost`; only local fallback states were seen.
- **Paddle checkout / entitlement grant** — no purchaser account; only the styled 402 refusal and landing copy were checked.
- **Populated review session created entirely through the lesson UI** — impossible for a cookie session (UI-5-01); cards were created via the app's own API and aged in the throwaway DB as described above.
- **Real share-token route** — the public proof page intentionally has no share control (UI-3-12).
- **Typed account deletion** — not attempted; both throwaway accounts remain intact.
- **`file://` static pages** — only served pages and a CDP offline reload were driven.
- **OS-level accessibility settings** — 200% zoom, forced colors and reduced motion were emulated via CDP, not set in the operating system; no screen reader was used.
- **Console errors on every page** — error hooks were not installed exhaustively; no JS error was observed in the flows driven.
- **Deep-dive technical accuracy** — content was exercised for UI behaviour only, not re-verified against the ELF spec.
- **Android client / other products** — out of scope.

## Summary by severity

| Severity | Count | IDs |
|---|---|---|
| P0 (blocking) | 0 | — |
| P1 (serious) | 6 | UI-5-01 … UI-5-06 |
| P2 (polish) | 10 | UI-5-07 … UI-5-16 |
| **Total** | **16** | (5 regressions / recurrences of earlier IDs) |


## Round 5 — fix results (2026-11-30)

All 16 findings were fixed in source and re-driven in a real browser (browser-use's
own Chromium, no change to the founder's Chrome profile) at 1038×799, 1024×900,
768×900 and 420×900. The r4 server was stopped; the final binary
`build/underlayer-ui-r5-final.exe` was built from `chemical.mod` with
`-bm-modules --no-cache` (exit 0) after a one-off local toolchain workaround: the
installed `TCCCompiler.exe` (24 Nov) predates two lines added to the compiler
tree's `lang/libs/dom/chemical.mod` (re-checked-out at 11:41 on 30 Nov), so a cold
cache could not parse that unrelated module. The file was restored byte-for-byte
after each attempt; no compiler source is part of this change. Static pages were
regenerated with `build_static.sh elf` (25 pages) and `build_static.sh front`
(4 pages). The server was restarted on port 9200 with the SAME disposable DB
`./build/ui-verify.db`, `COURSES_DIR=./courses`,
`PUBLIC_BASE_URL=http://localhost:9200`. Proof images are in
`build/ui-audit-round-5-fixed/` (gitignored). **Nothing was committed and nothing
was pushed.**

| ID | Disposition | Files changed | Screenshot proof | Gate / browser evidence |
|---|---|---|---|---|
| UI-5-01 | FIXED | `content/src/lesson_engagement_js.ch`, `content/src/{30 lesson files}*.ch` (identical `__ul_report_attempt` reporter), `content/src/lesson_assets.ch`, `content/src/exercise_ui_js.ch`, `content/src/lesson_standing_js.ch`, `content/src/certificate_claim_js.ch`, `tools/bearer_header_check.py`, `tools/cookie_progress_gate.py` (new) | `01-progress-pill.png` | Cookie-only learner: pill `Logged - read before` (no sign-in text), `/api/progress.concepts_started` 0→1. New gate: 10/10 checks — cookie login, no early return before the POST, `credentials:'same-origin'`, recorded:true, started>=1. `bearer_header_check` 554 files, 0 failures; selftest 7/7 (4 negative plants incl. both UI-5-01 forms, 3 positive controls). |
| UI-5-02 | FIXED | `web/src/pages_onboarding.ch`, `web/src/pages_onboarding_js.ch` | `13-onboarding-assigned-concept.png` | With 6/6 correct diagnostic answers + advanced choices the API now returns `starting_title=Relocation Types`, its own description `R_X86_64_64, PC32, PLT32.`, and `starting_prerequisite=Relocation Entries` (derived from the preceding manifest concept). Final card shows own title/description, "Your starting lesson" and "continues from Relocation Entries". |
| UI-5-03 | FIXED | `web/src/handlers_review.ch`, `web/src/handlers_review_page.ch`, `tools/review_card_gate.py` (new) | `02-review-card-question.png`, `03-review-answer-shown.png` | Due item `front="Explain in your own words: Bytes and Binary"`, `back="Understanding bytes. (Bytes and Binary)"`. Card shows question first, explicit **Show Answer** reveal, then Again/Hard/Good/Easy. Gate 11/11 (front/back non-empty, reveal step, aria-live, first-insert derivation). |
| UI-5-04 | FIXED | `web/src/pages_today.ch`, `tools/today_plan_gate.py` (new) | `04-today-planner-session.png` | A session created in `/study-plans` appears on `/today` as "Learn bytes · 25 min · Mark done"; "Study planner" link present; per-item completion PUTs `/api/study-plans/:id`. Gate 12/12, incl. both writers landing in the same table. |
| UI-5-05 | FIXED | `web/src/due_count.ch` (new, shared FSRS-filtered count), `web/src/handlers_review.ch`, `handlers_progress.ch`, `handlers_progress_json.ch`, `handlers_navigation.ch`, `handlers_dashboard.ch`, `tools/due_count_gate.py` (new) | `06-dashboard-dark.png`, `07-course-landing-due.png` | Live counts agree: `/api/review/due.total`, `/api/progress.concepts_due`, `/api/nav-status.due_reviews`, `/api/me/overview.courses[].concepts_due` all = 1 (and =2 with two aged cards). Course landing badge reads "1 due". Gate 11/11. "New" remains a deliberately different, labelled count. |
| UI-5-06 | FIXED | `web/src/pages_today.ch` | `04b-today-done.png`, `05-today-rebuilt-reset.png` | Build → 3 of 3 done / "Saved for today" / disabled; rebuild → "0 of 3 steps done.", enabled "Done for today", recap cleared. A generation counter discards stale in-flight responses. |
| UI-5-07 | FIXED | `web/src/next_step.ch`, `web/src/dashboard_assets.ch`, 17 lesson files (`.toc-list a` / `.toc-title` / hover) | `06-dashboard-light.png`, `09-deepdive-toc.png` | `.ns-rank` contrast 18.1:1 Light / 14.3:1 Dark; TOC link 19.1:1 on the dark card. |
| UI-5-08 | FIXED | `web/src/handlers_review_page.ch`, `content/src/journey_pacing.ch` | `03b-review-rating-feedback.png`, `14-relocation-finish-recap.png` | Rating feedback is rating-specific and lives in its own region; next card clears answer + feedback and announces "Card 2 of 2 - File Layout"; finish hides and empties `#ul-journey-feedback` (confirmed hidden/empty on the finish card). |
| UI-5-09 | FIXED | `web/src/next_step.ch` | `06-dashboard-dark.png`, `06-dashboard-light.png` | Dashboard text contains none of "costs more", "worth more", "got this wrong"; reasoning is now "scheduled for practice. Open it when you are ready."; a later all-correct rating clears the lifetime weakness recommendation. |
| UI-5-10 | FIXED | `content/src/lesson_nav_css.ch` | `10-more-open-1038.png`, `10-more-open-1024.png`, `10-more-open-768.png`, `10-more-open-420.png` | With More expanded at all four widths: panel `scrollWidth === clientWidth` and submenu `scrollWidth === clientWidth` (e.g. 405/405 and 173/173 at 420px); no document overflow. |
| UI-5-11 | FIXED | `web/src/next_step.ch`, `web/src/nav_bar.ch`, `web/src/pages_onboarding.ch`, `web/src/dashboard_assets.ch` (plus the shared blue→token sweep over 27 files) | `11-onboarding-orange.png`, `12-nav-badge-orange.png` | `.ns-go`, nav count badges, onboarding brand and primary all compute `rgb(255, 88, 51)`; queue badges use theme tokens. |
| UI-5-12 | FIXED | `content/src/lesson_nav_css.ch` (`--primary-foreground` dark ink), plus all primary-button rules routed through that token | `06-dashboard-dark.png`, `06-dashboard-light.png` | Primary buttons on `/review`, `/today`, `/settings`: `rgb(23,23,28)` on `rgb(255,88,51)` = 5.69:1 in both themes; dashboard due badge foreground-on-accent. `theme_check` 60/60 with a new computed-contrast assertion and a negative plant proving white-on-brand orange would fail (3.14:1). |
| UI-5-13 | FIXED | `web/src/handlers_review_page.ch` | `02-review-card-question.png`, `03-review-answer-shown.png`, `03b-review-rating-feedback.png` | `#card-prompt` and `#card-answer` are `aria-live="polite"`, `#card-feedback` is `role="status"`; focus moves to `#review-card` on a new card and to the first rating button after reveal; announcement "Card 1 of 2 - Bytes…". |
| UI-5-14 | FIXED | `content/src/journey_pedagogy.ch` | `14-relocation-finish-recap.png` | `jpCanDo` rejects instruction-shaped/`:`-terminated first sentences and derives the recap from the unit heading. Served relocation-types page has 10 `data-can-do` values, none ending in `:` and none echoing "Sort the relocation types…". Full 9-step journey was not re-driven end-to-end; the served attribute and a simulated finish card were verified. |
| UI-5-15 | FIXED | `web/src/pages_today.ch` | `04-today-planner-session.png` | Subtitle is the API message verbatim ("Today's plan is ready"), no appended "Your plan for today." — asserted in `today_plan_gate`. |
| UI-5-16 | FIXED | `content/src/lesson_tools_js.ch`, `content/src/lesson_tools.ch`, `content/src/lesson_tools_css.ch` | `15-note-deleted.png` | Deleting the only note via the widget renders "No notes yet." in the list and "Note deleted." in `#ul-note-state` (`role="status"`). |

### Gates re-run (final binary, 2026-11-30)

- `journey_quality_check.py --all --workers 8`: **369 passed, 0 failed**.
- `theme_check.py http://localhost:9200`: **ALL 60 CHECKS PASSED** (1 optional live-browser check skipped).
- `seo_surface_check.py`: **377 URLs consistent**.
- `security_check.py --port 9202 --db build/verify-ui-r5.db`: **ALL 73 CHECKS PASSED** on a fresh throwaway server.
- `anonymous_surface_check.py --base …:9200`: **0 failures** (94 routes, 4/4 gated pages).
- `anonymous_write_check.py`: **not run** — it requires a release build; the release binary in `build/` predates these fixes and a fresh release build is blocked by the compiler/library mismatch described above. The debug server correctly refuses to stand in for it.
- `quiz_parity_check.py --workers 8`: **332 passed, 1789/1789 options explained**.
- `explanation_check.py`: **366/366 traceable**, live submit PASS.
- `verify_graded_banks.py --existing`: **0 problem items**.
- `course_landing_contract.py --base …:9200`: **35/35 parity, 0 failures**.
- `specimen_link_check.py`: **0 failures** (served links not asserted by default — pre-existing).
- `metadata_check.py --require-migrated`: **35/35, 0 failures**.
- `proof_check.py --seed`: **0 failures**.
- `support_link_check.py`: **0 failures** (pre-existing `/privacy` warning about no `support@wiqis.com`).
- `discovery_check.py`: **0 failures**.
- `fsrs_roundtrip_check.py`: **10 checks, 0 failures**.
- `bearer_header_check.py`: **PASS — 554 files scanned, 0 empty/malformed Bearer headers, 0 cookie-blocking early returns**; selftest **7/7** with four negative plants (two new UI-5-01 plants would have caught the r4 misclassification).
- New gates: `cookie_progress_gate.py` **10/10**, `review_card_gate.py` **11/11**, `today_plan_gate.py` **12/12**, `due_count_gate.py` **11/11**.

Build/test: server `chemical.mod → build/underlayer-ui-r5-final.exe -bm-modules --no-cache` exit 0; static elf 25 pages + front 4 pages; `tests/chemical.mod → ../build/tests-ui-r5.exe --no-cache` built and ran **138 passed, 0 failed**.

No checker, guard, rate limit or test was weakened; all API additions are additive JSON. No commit, no push.
