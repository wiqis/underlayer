#!/usr/bin/env python3
"""UI-5-04 / UI-5-06 / UI-5-15 gate: Today is one view of the plan.

Today used to build its own localStorage plan and ignore /api/study-plans, so
a planner session never appeared. Rebuilding after "Done for today" could also
inherit the old completed state, and the subtitle appended a fixed suffix to
an already complete API message.

The live half proves both writers (Study planner and Build my day) land in the
same study_plans table. The static half proves the page reads that table, links
back to the planner, marks sessions complete there, resets on a rebuild and
uses the API message verbatim.

Usage: python3 tools/today_plan_gate.py [base-url]
Exit 0 all assertions held, 1 failure, 2 bad usage.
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
failures, checks = [], []
if '://' not in BASE or not re.match(r'^https?://localhost(:\d+)?/?$', BASE):
    print('FAIL: today_plan_gate refuses a non-local target: %s' % BASE)
    sys.exit(2)

jar = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))


def check(name, cond, detail=''):
    checks.append(name)
    print(('  PASS  ' if cond else '  FAIL  ') + name + (('  -- ' + detail) if detail else ''))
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
    email = 'today-gate-%d@test.dev' % time.time_ns()
    status, _ = call('/api/auth/register', 'POST', {
        'email': email, 'password': 'GatePass123!', 'name': 'Today Gate'})
    check('register a fresh cookie-only learner', 200 <= status < 300, str(status))
    today = date.today().isoformat()

    status, created = call('/api/study-plans', 'POST', {
        'course_id': 'elf', 'plan_date': today, 'start_hour': 9,
        'duration_minutes': 25, 'focus_concepts': 'bytes'})
    check('Study planner creates a session', 200 <= status < 300 and bool(created.get('id')), str(created)[:120])
    planner_id = created.get('id', '')

    status, built = call('/api/today/plan', 'POST', {'course_id': 'elf'})
    check('Build my day creates a plan row', 200 <= status < 300 and bool(built.get('plan_id')), str(built)[:120])
    build_id = built.get('plan_id', '')

    status, plans = call('/api/study-plans')
    ids = [p.get('id') for p in plans] if isinstance(plans, list) else []
    check('planner session is in /api/study-plans', planner_id in ids, str(ids)[:160])
    check('built plan is in the SAME /api/study-plans store', build_id in ids, str(ids)[:160])

    root = Path(__file__).resolve().parent.parent
    src = (root / 'web/src/pages_today.ch').read_text(encoding='utf-8')
    check("Today reads /api/study-plans", "'/api/study-plans'" in src)
    check('Today links to the Study planner', 'href="/study-plans"' in src)
    check('per-session completion goes through PUT /api/study-plans/:id',
          "method: 'PUT'" in src and "'/api/study-plans/' + encodeURIComponent" in src)
    check('a new plan resets completion (UI-5-06)', 'todayCompleted = false' in src and 'todaySessions = []' in src)
    check('a generation guard discards stale responses (UI-5-06)', 'todayGeneration' in src and 'gen !== todayGeneration' in src)
    check('subtitle uses the API message verbatim (UI-5-15)',
          'msg.textContent = d.message;' in src and "d.message + '. Your plan for today.'" not in src)
    check('localStorage is only an offline fallback', 'todayUseFallback' in src)

    print('\n%d checks, %d failures' % (len(checks), len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
