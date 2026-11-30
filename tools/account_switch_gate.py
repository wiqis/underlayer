#!/usr/bin/env python3
"""UI-7-02 gate: two accounts in ONE browser cannot share a Today plan.

The r7 finder switched accounts in a single browser and account B inherited
account A's day. The server already answered the right empty state; the leak
came from a browser-wide localStorage key. This gate uses ONE cookie jar (one
browser) through both accounts and asserts the server's answers are isolated,
then proves in source that the offline fallback is learner-keyed and cleared on
sign-out. No gate or guard is weakened; the assertions are additive.

Usage: python3 tools/account_switch_gate.py [base-url]
Exit 0 all assertions hold, 1 failure, 2 bad usage.
"""
import http.cookiejar
import json
import re
import sys
import time
import urllib.error
import urllib.request
from datetime import date
from pathlib import Path

BASE = sys.argv[1] if len(sys.argv) > 1 else 'http://localhost:9200'
TIMEOUT = 15
if not re.match(r'^https?://localhost(:\d+)?/?$', BASE):
    print('FAIL: account_switch_gate refuses a non-local target: %s' % BASE)
    sys.exit(2)

# ONE browser for both accounts.
jar = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))
checks, failures = [], []


def check(name, cond, detail=''):
    checks.append(name)
    print(('  PASS  ' if cond else '  FAIL  ') + name + (('  -- ' + str(detail)[:160]) if detail else ''))
    if not cond:
        failures.append(name)


def call(path, method='GET', payload=None):
    data = json.dumps(payload).encode('utf-8') if payload is not None else None
    headers = {'Content-Type': 'application/json'} if data else {}
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with opener.open(req, timeout=TIMEOUT) as resp:
            body = resp.read().decode('utf-8', 'replace')
            return resp.status, (json.loads(body) if body else {})
    except urllib.error.HTTPError as exc:
        return exc.code, {}


def main():
    stamp = time.time_ns()
    a = 'switch-a-%d@test.dev' % stamp
    b = 'switch-b-%d@test.dev' % stamp
    for email in (a, b):
        st, _ = call('/api/auth/register', 'POST', {
            'email': email, 'password': 'GatePass123!', 'display_name': email.split('@')[0]})
        check('register %s' % email.split('@')[0], 200 <= st < 300, st)

    # Account A: build a day.
    call('/api/auth/login', 'POST', {'email': a, 'password': 'GatePass123!'})
    today = date.today().isoformat()
    st, created = call('/api/study-plans', 'POST', {
        'course_id': 'elf', 'plan_date': today, 'start_hour': 9,
        'duration_minutes': 25, 'focus_concepts': 'bytes'})
    check('account A has a plan row', 200 <= st < 300 and bool(created.get('id')), created)
    st, a_plans = call('/api/study-plans')
    check('account A sees its plan', isinstance(a_plans, list) and len(a_plans) >= 1, len(a_plans) if isinstance(a_plans, list) else a_plans)
    st, a_today = call('/api/today')
    check('account A has a non-empty day', st == 200 and bool(a_today), a_today)

    # SAME browser cookie jar switches to account B.
    st, _ = call('/api/auth/login', 'POST', {'email': b, 'password': 'GatePass123!'})
    check('switch to account B in the same browser', 200 <= st < 300, st)
    st, b_plans = call('/api/study-plans')
    b_ids = [p.get('id') for p in b_plans] if isinstance(b_plans, list) else []
    check('account B sees NO plan from A', created.get('id') not in b_ids, b_ids)
    st, b_today = call('/api/today')
    check('account B gets the empty day', st == 200 and 'Ready when you are' in json.dumps(b_today), b_today)

    # Source proof: the fallback is learner-keyed and sign-out clears it.
    root = Path(__file__).resolve().parent.parent
    today_src = (root / 'web/src/pages_today.ch').read_text(encoding='utf-8', errors='replace')
    ident_src = (root / 'content/src/lesson_identity.ch').read_text(encoding='utf-8', errors='replace')
    check('fallback resolves the authenticated learner id',
          "fetch('/api/auth/me'" in today_src and 'me.learner_id' in today_src)
    check('fallback key is learner-scoped (UI-7-02)',
          "todayKey() { return 'ul_today_plan_v1_' + (todayOwner" in today_src)
    check('sign-out clears learner-keyed Today fallbacks',
          "indexOf('ul_today_plan_v1_') === 0" in ident_src and 'localStorage.removeItem(todayKeys' in ident_src)
    check('negative plant: browser-wide key would be rejected',
          "'ul_today_plan_v1_' + (todayGuest()" not in today_src)

    print('\n%d checks, %d failures' % (len(checks), len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
