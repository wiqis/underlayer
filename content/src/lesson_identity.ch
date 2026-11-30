// underlayer_content — WHO IS SIGNED IN, in the nav's own right-hand slot.
//
// THE SIGN-OUT BUTTON, and why it is here.  Measured 2026-10-02: /api/auth/me
// was called from zero of the 438 page builders in content/src.  The endpoint
// shipped, it works, and it is the one request whose answer changes what a
// reader should do next -- sign in or do not sign in.  Without it the nav's
// right-hand slot on a lesson page was an empty <div> (it has to be: a lesson
// page draws no theme toggle), and a reader had no way to tell an account from
// no account anywhere on the site.
//
// Showing the name is only half of it.  An identity slot with no way to end the
// session is worse on a shared machine than the empty div it replaced, because
// it now tells the next person at the keyboard whose account they are in and
// gives them nothing to do about it.  POST /api/auth/logout shipped with no UI
// consumer at all; this is that consumer, and it also closes the open P1 in
// docs/features-complete.md (7.1.18, "Auth-aware navbar: Login/Register links
// when logged out, profile + Logout when logged in").
//
// WHY IT IS IN THE NAV RATHER THAN IN THE LESSON TOOLS ROW.  The tools row is
// per-lesson and lives in content/src/lesson_tools.ch; this is per-SITE and
// belongs in the one component both layers render.  It is therefore emitted from
// render_site_nav, not render_lesson_nav, which means the collection pages in
// web/src get it too -- /courses, /dashboard, /search -- from the same six lines.
// A sign-in state that differs between a lesson and the course index is the same
// class of bug as a nav link that works on one and not the other.
//
// THE SHAPES, VERIFIED WITH CURL BEFORE ANY OF THIS WAS WRITTEN.  The logout
// shape is in here because it is not the obvious one:
//   POST /api/auth/me's sibling -- POST /api/auth/logout -> {"ok":true}
// and the METHOD matters.  DELETE /api/auth/logout is 404: app/main.ch registers
// POST only, and a client that guessed DELETE would have got a cheerful "Not
// Found" and kept the session.  After it, GET /api/auth/me answers 401.
//
//   GET /api/auth/me -> {"learner_id":"...","name":"...","email":"...",
//                        "username":"","display_name":"","avatar_url":""}
//   401 with {"error":"unauthorized"} when there is no valid session.
//
// WHICH NAME, AND WHY A RESOLVED SESSION DECIDES, NOT A NAME.  UI-6-01: a brand
// new learner registers with only an email and password, so display_name,
// username and name are ALL empty strings even though /api/auth/me answers 200.
// Deriving "signed in" from a non-empty name therefore rendered "Sign in" to a
// cookie-authenticated learner and hid the lesson tools.  The authoritative
// signal is the /api/auth/me result itself: me !== null means the server
// resolved a session.  The name is only a LABEL: first non-empty of
// display_name / username / name, then the email local part, then the neutral
// "Account".  The same resolved flag feeds __ulIdentitySignedIn, the nav chip
// and __ulBootTools through __ulWhenIdentity, so they can never disagree.
//
// NO TOKEN MEANS NO REQUEST AT ALL.  Backend-optional: on a file:// URL with no
// server the page still has to render its full lesson, and asking a server that
// is not there produces a console error rather than a page.  The local token
// read is wrapped in try/catch because localStorage throws outright in a
// browser with site data blocked, and a nav script that throws is a nav script
// that took the theme toggle with it.
//
// IT RE-DECLARES __ulToken / __ulHeaders GUARDED, for the reason written at
// length in lesson_standing_js.ch: the nav renders on collection pages that do
// not call render_lesson_engagement, so those helpers may not exist.  The `||`
// form is idempotent, so on a lesson page the engagement script's versions win
// and there is exactly one implementation of each.
//
// THE SIGNATURE MUST MATCH web/src/session_js.ch EXACTLY, and it did not until
// this was caught.  This version took no arguments.  The web-layer version
// takes `extra` and merges it into the returned headers, because __ulFetch uses
// it to attach a caller's headers.  Both were guarded with `||`, and the nav's
// block is emitted FIRST on any page that carries both -- so the nav's
// no-argument version won, and every `__ulHeaders(extra)` call in the web layer
// silently got a header object with the extra keys MISSING.  Nothing threw.  The
// request went out with the wrong headers and the page's own error handler
// blamed something else.
//
// That is the specific danger of a guarded global: the guard turns a
// signature mismatch from an error into a silent wrong answer.  When two
// implementations of one name exist, they must be the same shape -- and if they
// ever need to diverge, the second should take a different name, because a
// guarded global cannot express "these are compatible".
public namespace underlayer_content {

    public func render_identity_js(page : &mut HtmlPage) {
        #js {
            window.__ulToken = window.__ulToken || function() {
                var t = '';
                try { t = localStorage.getItem('session_token') || ''; } catch (e) { t = ''; }
                return t;
            };
            // `extra` IS LOAD-BEARING -- see the header note.  The web layer's __ulFetch
            // calls this as __ulHeaders(opts.headers) and relies on those keys
            // surviving.  A zero-argument version here wins the `||` race on
            // every nav-carrying page and drops them.
            window.__ulHeaders = window.__ulHeaders || function(extra) {
                var h = { 'Content-Type': 'application/json' };
                var t = window.__ulToken();
                if (t) { h['Authorization'] = 'Bearer ' + t; }
                if (extra) {
                    for (var k in extra) { h[k] = extra[k]; }
                }
                return h;
            };

            // RESOLVED IDENTITY, NOT A TOKEN.  A browser login keeps its
            // credential in an HttpOnly cookie and never writes localStorage;
            // gating a control on __ulToken() therefore hides it from the normal
            // signed-in reader (UI-4-03).  __ulPaintIdentity is called with the
            // answer from /api/auth/me (the server is the authority), so it is
            // the single place that declares "this browser is signed in".
            // Watchers are flushed once, on the first paint; later paints (_sign
            // out_) simply update the flag for anything that asks again.
            window.__ulIdentityWatchers = window.__ulIdentityWatchers || [];
            window.__ulIdentityResolved = false;
            window.__ulIdentitySignedIn = false;
            window.__ulWhenIdentity = function(cb) {
                if (typeof cb !== 'function') { return; }
                if (window.__ulIdentityResolved) { cb(window.__ulIdentitySignedIn); return; }
                window.__ulIdentityWatchers.push(cb);
            };

            // UI-7-01: a transport failure, a non-200 or a malformed body is an
            // UNKNOWN identity, not a definite "signed out" answer. Painting
            // null on a parse error is what stripped the nav chip and the lesson
            // tools from a real learner whose profile had one bad field. Leave
            // the last known state alone and keep the identity watchers pending;
            // the server remains the only authority on the session, so an
            // anonymous visitor still shows the static "Sign in" opener and a
            // genuinely signed-out reader is handled by the explicit paint(null)
            // in __ulSignOut / the deactivate flow.
            window.__ulPaintIdentityUnknown = function() {
                window.__ulIdentityResolved = false;
            };

            window.__ulPaintIdentity = function(me) {
                var slot = document.getElementById('ul-identity');
                if (!slot) { return; }
                // Hide the static opener UNCONDITIONALLY once this slot is
                // painted. The old test hid it only for a named account, so a
                // failed /api/auth/me (or an account with no display name) left
                // the static opener AND the slot's copy on screen at once.
                // This slot is now the single sign-in control on every page.
                var staticOpener = document.querySelector('.ul-nav-signin');
                if (staticOpener) { staticOpener.hidden = true; }
                slot.textContent = '';
                var who = '';
                // UI-6-01: a resolved /api/auth/me result IS the signed-in
                // signal. A blank display name must not turn a real session
                // into "Sign in" and strip the lesson tools.
                var signedIn = !!(me && !me.error);
                if (me) {
                    if (me.display_name) { who = me.display_name; }
                    else if (me.username) { who = me.username; }
                    else if (me.name) { who = me.name; }
                    else if (me.email) {
                        var at = me.email.indexOf('@');
                        who = at > 0 ? me.email.substring(0, at) : me.email;
                    }
                    else { who = 'Account'; }
                }
                // The one authoritative signed-in signal for client controls.
                // Cookie-only sessions resolve here even with no token in
                // localStorage, and even with an entirely blank profile.
                window.__ulIdentitySignedIn = signedIn;
                window.__ulIdentityResolved = true;
                var watchers = window.__ulIdentityWatchers || [];
                var wi = 0;
                while (wi < watchers.length) {
                    try { watchers[wi](window.__ulIdentitySignedIn); } catch (e) { }
                    wi = wi + 1;
                }
                window.__ulIdentityWatchers = [];
                // One identity answer drives the one lesson advisory too: a
                // signed-in reader never sees it, not even for a paint frame.
                if (typeof window.__ulPaintSigninAdvisory === 'function') {
                    window.__ulPaintSigninAdvisory(signedIn);
                }
                // A compact, NON-SENSITIVE display name is kept so an offline
                // reload (which cannot reach /api/auth/me) can still show who
                // was using this browser. It grants no access to gated data:
                // the server remains the only authority on the session.
                try {
                    if (who.length > 0) { localStorage.setItem('ul_identity_name', who); }
                    else { localStorage.removeItem('ul_identity_name'); }
                } catch (e) { }
                var initials = '';
                var parts = who.split(' ');
                var pi = 0;
                while (pi < parts.length) {
                    var part = parts[pi];
                    if (part.length > 0) { initials = initials + part.charAt(0).toUpperCase(); }
                    pi = pi + 1;
                }
                if (initials.length > 2) { initials = initials.substring(0, 2); }
                if (initials.length === 0) { initials = 'U'; }
                var link = document.createElement('a');
                if (who.length === 0) {
                    link.className = 'ul-signin';
                    // LOCAL href, never the account host.  It is the no-JS
                    // fallback; `data-auth-open` is what the shared dialog
                    // installer intercepts for a visitor with JavaScript.
                    link.href = '/sign-in';
                    link.setAttribute('data-auth-open', 'true');
                    link.textContent = 'Sign in';
                } else {
                    link.className = 'ul-signin ul-signed-in';
                    link.href = '/dashboard';
                    link.textContent = who;
                    link.setAttribute('title', who);
                    link.setAttribute('data-initials', initials);
                    // THE SIGN-OUT BUTTON, which is here because of what it would
                    // be like without it.  This slot did not exist before this
                    // change, so "advertise a signed-in state with no way to end
                    // it" would be a regression introduced by adding the name --
                    // and on a shared machine it is the whole reason a name is
                    // worth showing.  POST /api/auth/logout shipped and had no UI
                    // consumer; this is that consumer, and it closes the open P1
                    // in docs/features-complete.md (7.1.18).
                    var out = document.createElement('button');
                    out.type = 'button';
                    out.className = 'ul-signout';
                    out.id = 'ul-signout';
                    out.textContent = 'Sign out';
                    out.addEventListener('click', function() { window.__ulSignOut(); });
                    slot.appendChild(link);
                    slot.appendChild(out);
                    slot.hidden = false;
                    return;
                }
                slot.appendChild(link);
                slot.hidden = false;
            };

            // WHY __ulSignOut CALLS ONE LOCAL HELPER AND NOT FOUR FUNCTIONS FROM
            // THE OTHER COMPONENT.  This file is emitted by render_site_nav, so
            // it is on every page that has a nav; the tools row is emitted by
            // render_lesson_tools and is lesson-only.  Calling
            // window.__ulPaintBookmark() directly therefore assumes the tools are
            // present, and the non-vacuity proof in tools/integration_check.py
            // caught exactly that: with `render_lesson_tools(page)` removed, the
            // Sign out handler threw `__ulPaintBookmark is not a function` on
            // every page and the whole script block died -- so the nav could not
            // even repaint.  Each component has to be removable on its own, and
            // the guarded helper is the whole of that discipline here.
            window.__ulPaintBookmarkSafe = function() {
                if (typeof window.__ulPaintBookmark === 'function') {
                    window.__ulPaintBookmark(false);
                }
            };

            // WHY THERE IS NO RELOAD HERE, which is the obvious implementation and
            // the wrong one.  Reloading the page to redraw the nav would build a
            // new document, and the engagement script records a read on
            // DOMContentLoaded -- so signing out would count as having read the
            // lesson again.  A sign-out that inflates your own progress is worse
            // than a sign-out that leaves a chip briefly stale, so this repaints
            // in place: identity back to "Sign in", the lesson's action buttons
            // hidden again, and the signed-out line back.  The token is removed
            // from localStorage as well as the server, or the next page load
            // would send it again and get a 401.
            window.__ulSignOut = function() {
                fetch('/api/auth/logout', { method: 'POST', headers: window.__ulHeaders() })
                    .then(function(r) { return r.json(); })
                    .catch(function() { })
                    .then(function() {
                        try { localStorage.removeItem('session_token'); } catch (e) { }
                        try { localStorage.removeItem('ul_identity_name'); } catch (e) { }
                        // UI-7-02: drop every learner-keyed Today fallback so a
                        // different account in this browser cannot inherit the
                        // previous one's offline plan. Bounded prefix scan.
                        try {
                            var tk = 0;
                            var todayKeys = [];
                            while (tk < localStorage.length) {
                                var key = localStorage.key(tk);
                                if (key && key.indexOf('ul_today_plan_v1_') === 0) { todayKeys.push(key); }
                                tk = tk + 1;
                            }
                            var tki = 0;
                            while (tki < todayKeys.length) { localStorage.removeItem(todayKeys[tki]); tki = tki + 1; }
                        } catch (e) { }
                        window.__ulPaintIdentity(null);
                        var acts = document.getElementById('ul-tools-actions');
                        if (acts) { acts.hidden = true; }
                        // The single sign-in advisory is in signin_advisory.ch;
                        // the second copy in the tools row is gone.
                        window.__ulPaintBookmarkSafe();
                        var pill = document.getElementById('ul-progress-state');
                        if (pill) { pill.textContent = 'Signed out'; pill.className = 'ul-progress-state'; }
                    });
            };

            // A browser session is an HttpOnly cookie, not a localStorage
            // token. Asking /api/auth/me only when a local token exists made a
            // cookie-only sign-in look anonymous forever. Probe unconditionally
            // with same-origin credentials; the server's resolve_session_token
            // prefers a Bearer header but falls back to the cookie. Backend-
            // optional pages simply get a 401/transport error and paint
            // "Sign in", exactly as before.
            window.__ulShowOffline = function(offline) {
                var indicator = document.getElementById('ul-offline-indicator');
                if (indicator) { indicator.hidden = !offline; }
            };
            window.addEventListener('offline', function() { window.__ulShowOffline(true); });
            window.addEventListener('online', function() { window.__ulShowOffline(false); window.__ulLoadIdentity(); });

            window.__ulLoadIdentity = function() {
                // A cached page reloaded with no network cannot ask the server
                // who is signed in. Paint the last non-sensitive display name
                // and say plainly that work is being kept here; never paint a
                // name that was not already on this browser, and never unlock
                // any gated control on the strength of the cache alone.
                if (navigator.onLine === false) {
                    window.__ulShowOffline(true);
                    var cached = '';
                    try { cached = localStorage.getItem('ul_identity_name') || ''; } catch (e) { cached = ''; }
                    if (cached.length > 0) { window.__ulPaintIdentity({ display_name: cached }); }
                    else { window.__ulPaintIdentity(null); }
                    return;
                }
                window.__ulShowOffline(false);
                fetch('/api/auth/me', { credentials: 'same-origin', headers: window.__ulHeaders() })
                    .then(function(r) {
                        if (!r.ok) { window.__ulPaintIdentityUnknown(); return undefined; }
                        return r.json().catch(function() {
                            // A 200 with an unparsable body is exactly the
                            // malformed-field case: unknown, never signed-out.
                            window.__ulPaintIdentityUnknown();
                            return undefined;
                        });
                    })
                    .then(function(d) {
                        if (d === undefined) { return; }
                        if (!d || d.error) { window.__ulPaintIdentity(null); return; }
                        window.__ulPaintIdentity(d);
                    })
                    .catch(function() { window.__ulPaintIdentityUnknown(); });
            };

            document.addEventListener('DOMContentLoaded', function() { window.__ulLoadIdentity(); });
        }
    }

    public func render_identity_css(page : &mut HtmlPage) {
        #css {
            /* UI-7-03: cap the label and ellipsize it. The full name stays in
               the title attribute (set in __ulPaintIdentity) and in the
               accessible text, so nothing is lost -- only the visual width.
               inline-block is required: text-overflow has no effect on a flex
               container's bare text node. */
            .ul-signin { font-size: 0.9rem; font-weight: 600; color: hsl(var(--brand-text)); text-decoration: none; white-space: nowrap; min-height: 2.75rem; display: inline-block; box-sizing: border-box; max-width: 100%; min-width: 0; overflow: hidden; text-overflow: ellipsis; line-height: 2.75rem; padding: 0 0.7rem; border-radius: 6px; }
            .ul-signin:hover { text-decoration: underline; background: hsl(var(--accent)); }
            .ul-signed-in { color: hsl(var(--muted-foreground)); }
            .ul-signed-in:hover { color: hsl(var(--brand-text)); }
            .ul-signout { font: inherit; font-size: 0.8rem; font-weight: 600; padding: 0.5rem 0.65rem; min-height: 2.75rem; border: 1px solid hsl(var(--border)); border-radius: 6px; background: hsl(var(--card)); color: hsl(var(--muted-foreground)); cursor: pointer; white-space: nowrap; }
            .ul-signout:hover { background: hsl(var(--accent)); color: hsl(var(--foreground)); }
            /* UI-7-03: the identity slot is one flex item; without a cap a
               120-character name pushes the nav toggle off-screen at 768px. */
            .nav-identity { display: inline-flex; align-items: center; gap: 0.4rem; min-width: 0; max-width: 16rem; }
            .nav-identity .ul-signout { flex-shrink: 0; }
            .ul-nav-signin[hidden] { display: none; }
        }
    }

}