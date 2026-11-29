// underlayer_content — WHEN the tools row runs, and what it does when it cannot.
//
// SPLIT OUT OF lesson_tools_js.ch AND lesson_feedback_js.ch ONLY TO KEEP THOSE
// FILES UNDER 250 LINES (AGENTS.md).  Same namespace, one script block.
//
// REGISTERED ON DOMContentLoaded AND NOT ON pageshow, which is a decision and
// not an omission.  The engagement script needs both, because it POSTs an event
// and a bfcache restore must not count as a read.  Nothing here POSTs on load:
// the row does three GETs (bookmark state, this concept's notes, streak and
// achievement count), every one of them idempotent.  A restore that re-runs
// three reads costs a few milliseconds and cannot corrupt anything, and not
// registering a second listener is one less thing to get wrong than the
// engagement call already got wrong once (see lesson_engagement_boot.ch).
//
// THE THREE EXITS, IN ORDER, AND WHAT EACH ONE LEAVES THE READER WITH.
//
//   1. No lesson URL -- decline.  The nav is rendered by web/src on collection
//      pages too, and nothing in this row is about a lesson.  The row stays
//      hidden, exactly as the engagement script declines.  If this is wrong on
//      some page, the symptom is an absent control, not a broken page.
//
//   2. No token -- reveal the row and say what a signed-in learner could do.
//      NOT hidden.  The design rule is backend-optional: content is
//      self-contained and no feature may gate it, and the corollary the founder
//      asked for by name is that a signed-out learner must not be quietly
//      denied a feature they could have.  One line of text, no buttons, no
//      request.  The lesson above it is untouched either way.
//
//   3. Token -- wire the handlers and load the four reads.
//
// NOTHING IN THIS FILE CAN MAKE A LESSON FAIL.  Every branch is a
// getElementById that returns null off this page, and every fetch is followed by
// a .catch that does nothing.  There is no throw path and no way to hide the
// lesson body, which is above this row in the document.
public namespace underlayer_content {

    public func render_lesson_tools_boot(page : &mut HtmlPage) {
        #js {
            // An empty rounded bar under the progress ribbon is not a tools
            // row: it is a box with nothing in it (UI-3-08). Mark that state
            // with a class, never by changing `hidden`, so the row's own gate
            // still sees the same DOM contract. Recompute whenever chips or
            // actions are painted by the asynchronous identity/standing reads.
            window.__ulToolsEmptySync = function() {
                var row = document.getElementById('ul-tools');
                if (!row || row.hidden) { return; }
                // Measure FRESH. The class itself sets display:none, so leaving
                // it on while measuring would make every child look invisible
                // and the row could never come back after a journey deep-dive
                // restored it (UI-4-03).
                row.classList.remove('ul-tools-empty');
                var candidates = row.querySelectorAll('.ul-chip, .ul-tool, .ul-panel, .ul-tools-offline');
                var any = false;
                var i = 0;
                while (i < candidates.length) {
                    var el = candidates[i];
                    var hiddenAncestor = el.closest ? el.closest('[hidden]') : null;
                    if (!hiddenAncestor && getComputedStyle(el).display !== 'none') {
                        var r = el.getBoundingClientRect();
                        if (r.height > 2 && r.width > 2) { any = true; break; }
                    }
                    i = i + 1;
                }
                if (any) { row.classList.remove('ul-tools-empty'); }
                else { row.classList.add('ul-tools-empty'); }
            };
            window.__ulBootTools = function() {
                var row = document.getElementById('ul-tools');
                if (!row) { return; }
                var ctx = window.__ulPosition();
                if (ctx === null) {
                    row.hidden = true;
                    return;
                }
                row.hidden = false;
                // The gate is the RESOLVED identity from /api/auth/me, not a
                // localStorage token. A normal browser login only sets an
                // HttpOnly cookie; gating on the token hid every tool from that
                // reader (UI-4-03). Fall back to the token only when the shared
                // identity watcher is genuinely absent (a component removed by
                // a non-vacuity check), so this file stays independently
                // removable and can never throw.
                var whenIdentity = window.__ulWhenIdentity;
                if (typeof whenIdentity !== 'function') {
                    whenIdentity = function(cb) {
                        var t = '';
                        try { t = window.__ulToken(); } catch (e) { t = ''; }
                        cb(!!(t && t.length > 0));
                    };
                }
                whenIdentity(function(signedIn) {
                    if (!signedIn) {
                        // The one sign-in advisory lives in signin_advisory.ch
                        // and is painted by the nav's identity loader. No copy.
                        if (typeof window.__ulPaintSigninAdvisory === 'function') {
                            window.__ulPaintSigninAdvisory(false);
                        }
                        return;
                    }
                    var acts = document.getElementById('ul-tools-actions');
                    if (acts) { acts.hidden = false; }
                    if (typeof window.__ulWireTools === 'function') { window.__ulWireTools(ctx); }
                    if (typeof window.__ulLoadBookmark === 'function') { window.__ulLoadBookmark(ctx); }
                    if (typeof window.__ulLoadNotes === 'function') { window.__ulLoadNotes(ctx); }
                    if (typeof window.__ulLoadStanding === 'function') { window.__ulLoadStanding(); }
                });
            };
            document.addEventListener('DOMContentLoaded', function() {
                window.__ulBootTools();
                // Bounded re-checks only. An observer here fired on the class
                // this very function writes and could keep the main thread
                // busy on a slow machine; a delayed pass after the standing
                // and identity reads settle is enough.
                // Guarded because the Node harness that proves the lesson's
                // script is executable stubs `window` without setTimeout; a
                // bare window.setTimeout there aborted the whole script block.
                var schedule = (typeof window.setTimeout === 'function') ? window.setTimeout : (function(fn, ms) { return fn; });
                schedule(window.__ulToolsEmptySync, 600);
                schedule(window.__ulToolsEmptySync, 1500);
                schedule(window.__ulToolsEmptySync, 3000);
            });
        }
    }

}