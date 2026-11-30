#!/usr/bin/env python3
"""UI-5-05 gate: every surface prints ONE definition of "due".

The review page filtered by FSRS retrievability (1 card), while the dashboard,
progress, nav badge and course landing counted raw rows whose next_review had
passed (4 cards). This gate creates a due card for a throwaway cookie learner,
then asserts the four JSON answers agree. It also checks that every server
surface calls the shared count_due_reviews helper.

Usage: python3 tools/due_count_gate.py [base-url]
Exit 0 all assertions held, 1 failure, 2 bad usage.
"""
import http.cookiejar
import json
import re
import sqlite3
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

BASE = sys.argv[1] if len(sys.argv) > 1 else 'http://localhost:9200'
TIMEOUT = 15
failures, checks = [], []
if '://' not in BASE or not re.match(r'^https?://localhost(:\d+)?/?$', BASE):
    print('FAIL: due_count_gate refuses a non-local target: %s' % BASE)
    sys.exit(2)

jar = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))


def check(name, cond, detail=''):
    checks.append(name)
    print(('  PASS  ' if cond else '  FAIL  ') + name + (('  -- ' + detail) if detail else ''))
    if not cond:
        failures.append(name)


def get(path):
    try:
        with opener.open(urllib.request.Request(BASE + path), timeout=TIMEOUT) as resp:
            return resp.status, json.loads(resp.read().decode('utf-8', 'replace'))
    except urllib.error.HTTPError as exc:
        return exc.code, {}


def post(path, payload):
    req = urllib.request.Request(BASE + path, data=json.dumps(payload).encode('utf-8'),
                                 headers={'Content-Type': 'application/json'}, method='POST')
    try:
        with opener.open(req, timeout=TIMEOUT) as resp:
            return resp.status, json.loads(resp.read().decode('utf-8', 'replace'))
    except urllib.error.HTTPError as exc:
        return exc.code, {}


def main():
    email = 'due-gate-%d@test.dev' % time.time_ns()
    status, _ = post('/api/auth/register', {'email': email, 'password': 'GatePass123!', 'name': 'Due Gate'})
    check('register a fresh cookie-only learner', 200 <= status < 300, str(status))
    status, me = get('/api/auth/me')
    learner_id = str(me.get('learner_id', '')) if isinstance(me, dict) else ''

    # A read records the enrollment so /api/me/overview names this course.
    post('/api/learning/view', {'course_id': 'elf', 'concept_id': 'bytes'})
    # Make two real due items through the app's own quiz path.
    for concept in ('bytes', 'file-layout'):
        post('/api/review/submit', {'course_id': 'elf', 'concept_id': concept, 'rating': 3})
    db_path = Path(__file__).resolve().parent.parent / 'build' / 'ui-verify.db'
    if db_path.exists() and learner_id:
        conn = sqlite3.connect(str(db_path), timeout=10)
        try:
            conn.execute("UPDATE review_items SET next_review = 0, last_review = 0 WHERE learner_id = ?", (learner_id,))
            conn.commit()
        finally:
            conn.close()

    due = get('/api/review/due?course_id=elf&limit=50')[1]
    progress = get('/api/progress?course_id=elf')[1]
    nav = get('/api/nav-status?course_id=elf')[1]
    overview = get('/api/me/overview')[1]

    due_total = int(due.get('total', -1)) if isinstance(due, dict) else -1
    progress_due = int(progress.get('concepts_due', -1)) if isinstance(progress, dict) else -1
    nav_due = int(nav.get('due_reviews', -1)) if isinstance(nav, dict) else -1
    overview_due = -1
    if isinstance(overview, dict):
        for course in overview.get('courses', []):
            if course.get('course_id') == 'elf':
                overview_due = int(course.get('concepts_due', -1))
    check('a real due queue exists', due_total >= 1, 'review/due.total=%d' % due_total)
    check('/api/progress.concepts_due agrees with /api/review/due.total',
          progress_due == due_total, 'progress=%d due=%d' % (progress_due, due_total))
    check('/api/nav-status.due_reviews agrees with /api/review/due.total',
          nav_due == due_total, 'nav=%d due=%d' % (nav_due, due_total))
    check('/api/me/overview.concepts_due agrees with /api/review/due.total',
          overview_due == due_total, 'overview=%d due=%d' % (overview_due, due_total))

    root = Path(__file__).resolve().parent.parent
    shared = (root / 'web/src/due_count.ch').read_text(encoding='utf-8')
    check('shared helper implements the FSRS filter', 'fsrs_retrievability' in shared and 'target_retention' in shared)
    for name in ('handlers_review.ch', 'handlers_progress.ch', 'handlers_progress_json.ch',
                 'handlers_navigation.ch', 'handlers_dashboard.ch'):
        text = (root / 'web/src' / name).read_text(encoding='utf-8')
        check('%s uses count_due_reviews' % name, 'count_due_reviews(' in text)

    print('\n%d checks, %d failures' % (len(checks), len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
