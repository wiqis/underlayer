#!/usr/bin/env python3
"""Static gate: shipped client JS must never send an empty/malformed Bearer,
and must never gate a progress write on a client-side token alone.

The browser's credential is the HttpOnly `ul_session` cookie.  A cookie-only
login has NO `localStorage.session_token`, so a client that builds
`Authorization: Bearer <getItem(...) || ''>` sends the literal malformed header
`Bearer ` on every request (UI-3-03, UI-4-02).  A closely related defect is an
early return on an empty token before a write/report POST: the cookie is never
sent and the learner's progress is silently lost (UI-5-01).  The r4 gate
misclassified that construction as a "safe guarded if(t)" because it only
looked at header construction, not at what the guard returned from.  This gate
now checks both.

The gate fails on those constructions in shipped client JS.  It is deliberately
static: it runs on the .ch sources (whose #js blocks and append_view literals
become the browser JS) and on any generated .js in build/site/assets.  It never
touches a network target, and it refuses a target that looks like a host/URL.

Safe patterns are accepted:
  * no Authorization header at all (cookie only, credentials:'same-origin');
  * `if (t) { h['Authorization'] = 'Bearer ' + t; }` (guarded, non-empty);
  * `if (t && !cookie_session) { ... }` (the shared session_js.ch helper);
  * a guard such as `if (!changes.length || !token) { return; }` when the
    guarded function contains NO fetch at all (pure local work);
  * an early return on a NON-token variable, e.g. `if (!el) { return; }`.

Negative plants (`--selftest`) re-introduce the UI-4-02 header pattern AND the
UI-5-01 early-return-before-POST pattern; both must be rejected.  Positive
controls (guarded header, cookie-only fetch, non-token guard) must be accepted.
"""

import argparse
import re
import sys
from pathlib import Path

# Directories whose .ch files emit browser JavaScript.  Kept explicit so the
# gate cannot silently stop covering a layer.
SOURCE_DIRS = ("web/src", "content/src", "app")
# Generated client JS, if the frozen site has been built.
ASSET_GLOBS = ("build/site/assets/*.js", "courses/*/output/*.js")

# An inline construction straight from localStorage with an empty fallback,
# e.g.  {"Authorization": "Bearer " + (localStorage.getItem("session_token") || "")}
INLINE_LOCALSTORAGE = re.compile(
    r"Authorization\s*['\"]?\s*[:=]\s*['\"]Bearer\s+['\"]\s*\+\s*\(?\s*"
    r"localStorage\.getItem\s*\(",
    re.IGNORECASE,
)

# A header value built from a variable whose inline fallback is an empty string.
INLINE_EMPTY_FALLBACK = re.compile(
    r"Authorization\s*['\"]?\s*[:=]\s*['\"]Bearer\s+['\"]\s*\+\s*\(?\s*"
    r"[A-Za-z_$][\w$]*\s*\|\|\s*['\"]{2}",
    re.IGNORECASE,
)

# `Authorization: 'Bearer ' + <var>` and the variable is assigned from
# localStorage with `|| ''`. Guard detection happens per occurrence below.
VAR_BEARER = re.compile(
    r"Authorization\s*['\"]?\s*[:=]\s*['\"]Bearer\s+['\"]\s*\+\s*\(?\s*"
    r"([A-Za-z_$][\w$]*)",
    re.IGNORECASE,
)
VAR_FROM_STORAGE = re.compile(
    r"(?:var\s+)?%s\s*=\s*(?:.*?)localStorage\.getItem\s*\(" % re.escape("{}")
)
# A guard on the variable in the preceding window, in any common spelling.
GUARD = re.compile(
    r"\bif\s*\(\s*!?\s*%s\b|\bif\s*\(\s*%s\s*\.\s*length\s*[=!]==?\s*0"
)

# UI-5-01: an early return whose condition tests a token for emptiness, e.g.
#   if (!t) { return; }
#   if (t.length === 0) { window.__ulPill('Sign in...'); return; }
#   if (token.length === 0) { return; }
# The body is confined to one block (no nested '}' allowed), so a local
# `if (!el) { ... }` guard elsewhere cannot be swept in.
EMPTY_TOKEN_RETURN = re.compile(
    r"if\s*\(\s*!?\s*(?P<var>[A-Za-z_$][\w$]*)\s*"
    r"(?:\.\s*length\s*===?\s*0|\s*==?\s*['\"]{2})?\s*\)\s*\{\s*"
    r"(?P<body>[^}]*?)\breturn\s*;",
    re.DOTALL,
)
# A write/report fetch. An early return on a token before one of these is the
# exact UI-5-01 shape: the cookie is the only credential a browser login has.
WRITE_FETCH = re.compile(r"fetch\s*\([^;]{0,400}?method\s*:\s*['\"]POST['\"]", re.DOTALL)
# Bound the search to the enclosing function so an unrelated POST in another
# function in the same file does not make a safe local guard look suspicious.
FUNC_START = re.compile(r"(?:function\s+[\w$]*|window\.[\w$]*\s*=\s*function)\s*\([^)]*\)\s*\{")


def _is_guarded(text: str, pos: int, var: str) -> bool:
    """Is the bearer construction at pos protected by a non-empty check?"""
    window = text[max(0, pos - 2000):pos]
    v = re.escape(var)
    # A guard can be a standalone check or one term of a compound condition,
    # e.g. `if (!changes.length || !token) { return; }`.
    guard = re.compile(
        r"\bif\s*\([^)]*\b" + v + r"\b[^)]*\)"
        r"|\bif\s*\([^)]*!\s*" + v + r"\b[^)]*\)"
        r"|" + v + r"\s*\?\s*['\"]Bearer\s+['\"]"
    )
    return bool(guard.search(window))


def _from_localstorage(text: str, var: str, before: int) -> bool:
    """Was var assigned from localStorage earlier in the file?"""
    return bool(re.search(
        r"(?:var\s+)?" + re.escape(var) + r"\s*=\s*[^;\n]*localStorage\.getItem",
        text[:before],
    ))


def _early_return_hits(text: str):
    """UI-5-01: yield positions where an empty-token early return gates a POST.

    Only token variables read from localStorage count.  An early return on a
    DOM element (`if (!el) { return; }`) or on a context object is safe and is
    deliberately left alone.  The POST must be in the same function block.
    """
    hits = []
    for m in EMPTY_TOKEN_RETURN.finditer(text):
        var = m.group("var")
        if not _from_localstorage(text, var, m.start()):
            continue
        # The enclosing function starts at the last `function ... {` before
        # this point; take the slice up to the next 4000 chars (a function in
        # these sources is far shorter) and look for a POST in it.
        starts = list(FUNC_START.finditer(text, 0, m.start()))
        start = starts[-1].end() if starts else 0
        scope = text[start:m.start() + 4000]
        if WRITE_FETCH.search(scope):
            hits.append((m.start(), "early return on empty token '%s' before a write/report POST (cookie session never reaches the server)" % var))
    return hits


def _bad_occurrences(text: str):
    """Yield (line, reason) for every anti-pattern occurrence in one file."""
    hits = []
    for m in INLINE_LOCALSTORAGE.finditer(text):
        hits.append((m.start(), "inline localStorage token in an Authorization header"))
    for m in INLINE_EMPTY_FALLBACK.finditer(text):
        hits.append((m.start(), "Bearer built from a possibly-empty token fallback"))
    for m in VAR_BEARER.finditer(text):
        var = m.group(1)
        # Only care about variables that actually come from localStorage.
        if not _from_localstorage(text, var, m.start()):
            continue
        if _is_guarded(text, m.start(), var):
            continue
        hits.append((m.start(), "Bearer built from an unguarded localStorage token '%s'" % var))
    hits.extend(_early_return_hits(text))
    for pos, reason in hits:
        yield text.count("\n", 0, pos) + 1, reason


def _collect_files(root: Path):
    files = []
    for rel in SOURCE_DIRS:
        d = root / rel
        if d.exists():
            files.extend(sorted(d.rglob("*.ch")))
    for pattern in ASSET_GLOBS:
        files.extend(sorted(root.glob(pattern)))
    return [f for f in files if f.is_file()]


def check(root: Path) -> int:
    files = _collect_files(root)
    failures = []
    for path in files:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError as exc:
            failures.append((path, 0, "unreadable: %s" % exc))
            continue
        for line, reason in _bad_occurrences(text):
            failures.append((path, line, reason))
    if failures:
        print("FAIL: bearer_header_check: %d anti-pattern occurrence(s)" % len(failures))
        for path, line, reason in failures:
            try:
                rel = path.relative_to(root)
            except ValueError:
                rel = path
            print("  %s:%d: %s" % (rel, line, reason))
        return 1
    print("PASS: bearer_header_check: %d files scanned, 0 empty/malformed Bearer headers, 0 cookie-blocking early returns" % len(files))
    return 0


def selftest() -> int:
    bad = """#js {
        function authHeaders(extra) {
            var headers = { "Authorization": "Bearer " + (localStorage.getItem("session_token") || "") };
            return headers;
        }
        fetch("/api/study-plans", { headers: authHeaders(null) });
    }"""
    bad_var = """#js {
        var token = localStorage.getItem('session_token') || '';
        var h = { 'Authorization': 'Bearer ' + token };
        fetch('/api/x', { headers: h });
    }"""
    # UI-5-01 negative plant 1: the per-lesson reporter shape. The r4 gate
    # misclassified this as "safe guarded if(t)".
    bad_reporter = """#js {
        function __ul_report_attempt(correct) {
            var ctx = __ul_ctx();
            if (!ctx) { return; }
            var t = localStorage.getItem('session_token') || '';
            if (!t) { return; }
            var url = '/api/review/submit?concept_id=x';
            try { fetch(url, { method: 'POST', headers: { 'Authorization': 'Bearer ' + t } }).catch(function() {}); } catch (e) {}
        }
    }"""
    # UI-5-01 negative plant 2: the engagement reporter shape, with a pill
    # statement inside the early-return block.
    bad_engagement = """#js {
        window.__ulReportRead = function(ctx) {
            var t = localStorage.getItem('session_token') || '';
            if (t.length === 0) {
                window.__ulPill('Sign in to record your progress', '');
                return;
            }
            fetch('/api/learning/view', { method: 'POST', headers: { 'Authorization': 'Bearer ' + t } });
        };
    }"""
    good_guarded = """#js {
        var t = localStorage.getItem('session_token') || '';
        if (t) { h['Authorization'] = 'Bearer ' + t; }
        fetch('/api/x', { credentials: 'same-origin', headers: h });
    }"""
    good_cookie = """#js {
        fetch('/api/x', { method: 'POST', credentials: 'same-origin', headers: h });
    }"""
    # A non-token early return in a function that also POSTs is safe.
    good_non_token = """#js {
        function go(el) {
            if (!el) { return; }
            fetch('/api/x', { method: 'POST', credentials: 'same-origin' });
        }
    }"""
    ok = True
    for name, sample, expected in (
        ("negative plant (inline)", bad, True),
        ("negative plant (unguarded var)", bad_var, True),
        ("negative plant (UI-5-01 reporter early return)", bad_reporter, True),
        ("negative plant (UI-5-01 engagement early return)", bad_engagement, True),
        ("positive control (guarded)", good_guarded, False),
        ("positive control (cookie only POST)", good_cookie, False),
        ("positive control (non-token early return)", good_non_token, False),
    ):
        found = bool(list(_bad_occurrences(sample)))
        status = "OK" if found == expected else "BAD"
        if found != expected:
            ok = False
        print("  %s %s: detected=%s expected=%s" % (status, name, found, expected))
    print("PASS: bearer_header_check --selftest" if ok else "FAIL: bearer_header_check --selftest")
    return 0 if ok else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", nargs="?", default=".", help="repository root (local path only)")
    parser.add_argument("--selftest", action="store_true", help="run negative plants and positive controls")
    args = parser.parse_args()
    if args.selftest:
        return selftest()
    target = args.root
    if "://" in target or re.match(r"^[A-Za-z][\w+.-]*@", target):
        print("FAIL: bearer_header_check refuses a non-local target: %s" % target)
        return 2
    root = Path(target).resolve()
    if not root.is_dir():
        print("FAIL: not a directory: %s" % target)
        return 2
    return check(root)


if __name__ == "__main__":
    sys.exit(main())
