#!/usr/bin/env python3
"""UI-5-01 gate: a cookie-only learner's completed lesson records progress.

The r4 bearer-header gate classified `lesson_engagement_js.ch` as a "safe
guarded if(t)" because it only looked at header construction. The guard was
actually `if (t.length === 0) { window.__ulPill('Sign in...'); return; }`, so
every normal browser login (session in the HttpOnly cookie, no localStorage
token) skipped the only progress write on the platform.

This gate replays the exact request the page script makes, with a fresh
throwaway learner whose ONLY credential is the cookie. It also asserts the
served script no longer early-returns before the POST. No server auth is
weakened: the handler still calls auth_get_learner_id.

Usage: python3 tools/cookie_progress_gate.py [base-url]
Exit 0 all assertions held, 1 failure, 2 bad usage.
"""
import http.cookiejar
import json
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

BASE = sys.argv[1] if len(sys.argv) > 1 else 'http://localhost:9200'
TIMEOUT = 15
failures = []
checks = []
if '://' not in BASE or not re.match(r'^https?://localhost(:\d+)?/?$', BASE):
    print('FAIL: cookie_progress_gate refuses a non-local target: %s' % BASE)
    sys.exit(2)

jar = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))


def check(name, cond, detail=''):
    checks.append(name)
    print(('  PASS  ' if cond else '  FAIL  ') + name + (('  -- ' + detail) if detail else ''))
    if not cond:
        failures.append(name)


def request(path, method='GET', payload=None, want_json=True):
    url = BASE + path
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode('utf-8')
        headers['Content-Type'] = 'application/json'
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with opener.open(req, timeout=TIMEOUT) as resp:
            body = resp.read().decode('utf-8', 'replace')
            return resp.status, (json.loads(body) if want_json and body else body)
    except urllib.error.HTTPError as exc:
        body = exc.read().decode('utf-8', 'replace')
        try:
            return exc.code, json.loads(body) if body else {}
        except ValueError:
            return exc.code, body


def main():
    email = 'cookie-gate-%d@test.dev' % (__import__('time').time_ns())
    status, reg = request('/api/auth/register', 'POST', {
        'email': email, 'password': 'GatePass123!', 'name': 'Cookie Gate'
    })
    check('register a fresh throwaway learner', 200 <= status < 300 and isinstance(reg, dict), str(status))
    cookie_names = [c.name for c in jar]
    check('login sets the HttpOnly session cookie', any('session' in n for n in cookie_names), str(cookie_names))

    status, me = request('/api/auth/me')
    check('/api/auth/me resolves the cookie with no Authorization header', status == 200 and isinstance(me, dict), str(status))

    status, lesson = request('/courses/elf/lessons/bytes', want_json=False)
    html = lesson if isinstance(lesson, str) else ''
    check('serve a real lesson page', status == 200 and 'id="ul-progress-state"' in html, str(status))
    # Extract the inline script that defines __ulReportRead.
    scripts = re.findall(r'<script[^>]*>(.*?)</script>', html, re.S)
    reporter = ''
    for s in scripts:
        if '__ulReportRead' in s:
            reporter = s
            break
    check('served page carries __ulReportRead', bool(reporter))
    early = re.search(r"__ulReportRead\s*=\s*function[\s\S]{0,600}?if\s*\(\s*[^)]*(?:length\s*===?\s*0|!\s*t)[^)]*\)\s*\{[^}]*return\s*;", reporter)
    check('no early return on an empty token before the progress POST', not early)
    check('progress POST sends credentials: same-origin', "credentials: 'same-origin'" in reporter or 'credentials:"same-origin"' in reporter)

    before = request('/api/progress/elf')[1]
    started_before = int(before.get('concepts_started', 0)) if isinstance(before, dict) else 0

    status, recorded = request('/api/learning/view', 'POST', {'course_id': 'elf', 'concept_id': 'bytes'})
    check('cookie-only /api/learning/view is recorded', status == 200 and isinstance(recorded, dict) and recorded.get('recorded') is True, str(recorded)[:200])

    after = request('/api/progress/elf')[1]
    started_after = int(after.get('concepts_started', 0)) if isinstance(after, dict) else 0
    check('/api/progress.concepts_started >= 1 after one cookie journey', started_after >= 1 and started_after > started_before,
          'before=%d after=%d' % (started_before, started_after))

    check('served script does not print the false sign-in pill on an empty token',
          not re.search(r"if\s*\(\s*t\.length\s*===\s*0\s*\)\s*\{[^}]*Sign in to record your progress", reporter))

    print('\n%d checks, %d failures' % (len(checks), len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
