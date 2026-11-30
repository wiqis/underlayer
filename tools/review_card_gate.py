#!/usr/bin/env python3
"""UI-5-03 gate: a review card has a real question, an answer and a Show Answer step.

Before this fix, the first /api/review/submit from a lesson inserted a row with
empty front/back. The card then showed only the concept label and a generic
"think about what you know" instruction, and the learner was asked to rate
recall against nothing. This gate drives the app's own API with a cookie-only
session, asserts the stored card text is non-empty, and checks the served page
has the explicit reveal step.

Usage: python3 tools/review_card_gate.py [base-url]
Exit 0 all assertions held, 1 failure, 2 bad usage.
"""
import http.cookiejar
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = sys.argv[1] if len(sys.argv) > 1 else 'http://localhost:9200'
TIMEOUT = 15
failures, checks = [], []
if '://' not in BASE or not re.match(r'^https?://localhost(:\d+)?/?$', BASE):
    print('FAIL: review_card_gate refuses a non-local target: %s' % BASE)
    sys.exit(2)

jar = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))


def check(name, cond, detail=''):
    checks.append(name)
    print(('  PASS  ' if cond else '  FAIL  ') + name + (('  -- ' + detail) if detail else ''))
    if not cond:
        failures.append(name)


def request(path, method='GET', payload=None, want_json=True):
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode('utf-8')
        headers['Content-Type'] = 'application/json'
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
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
    email = 'review-gate-%d@test.dev' % time.time_ns()
    status, _ = request('/api/auth/register', 'POST', {
        'email': email, 'password': 'GatePass123!', 'name': 'Review Gate'})
    check('register a fresh cookie-only learner', 200 <= status < 300, str(status))

    status, me = request('/api/auth/me')
    learner_id = str(me.get('learner_id', '')) if isinstance(me, dict) else ''
    check('cookie session resolves a learner id', len(learner_id) > 0, learner_id[:40])

    # The lesson's own reporter path: one quiz answer on a real concept.
    status, submitted = request('/api/review/submit', 'POST', {
        'course_id': 'elf', 'concept_id': 'bytes', 'rating': 3})
    check('lesson quiz report recorded with the cookie', status == 200 and isinstance(submitted, dict), str(submitted)[:160])

    # A Good rating schedules the card days ahead. This gate is about card
    # TEXT, not scheduling, so age this throwaway row only in the disposable
    # local DB to make it due -- exactly the technique the finder used.
    import sqlite3
    from pathlib import Path
    root = Path(__file__).resolve().parent.parent
    db_path = root / 'build' / 'ui-verify.db'
    if db_path.exists() and learner_id:
        conn = sqlite3.connect(str(db_path), timeout=10)
        try:
            conn.execute("UPDATE review_items SET next_review = 0, last_review = 0 WHERE learner_id = ? AND concept_id = 'bytes'", (learner_id,))
            conn.commit()
        finally:
            conn.close()

    status, due = request('/api/review/due?course_id=elf&limit=50')
    items = due.get('items', []) if isinstance(due, dict) else []
    mine = [i for i in items if (i.get('concept') == 'bytes' or i.get('concept_id') == 'bytes')]
    check('the answered concept appears in /api/review/due', len(mine) >= 1, 'items=%d' % len(items))
    if not mine:
        print('\n%d checks, %d failures' % (len(checks), len(failures)))
        return 1
    item = mine[0]
    front = str(item.get('front', ''))
    back = str(item.get('back', ''))
    check('card front is non-empty', len(front.strip()) > 0, repr(front[:120]))
    check('card back is non-empty', len(back.strip()) > 0, repr(back[:120]))
    check('front is a question about the concept', 'bytes' in front.lower() or 'what' in front.lower(), repr(front[:120]))

    page = (root / 'web/src/handlers_review_page.ch').read_text(encoding='utf-8')
    handler = (root / 'web/src/handlers_review.ch').read_text(encoding='utf-8')
    check('page has an explicit Show Answer control', '"Show Answer"' in page and 'showAnswerButton' in page)
    check('page clears the previous card answer and feedback', "answer.textContent = ''" in page and 'feedback.textContent = ' in page)
    check('answer region is announced', 'id="card-answer"' in page and 'aria-live="polite"' in page)
    check('first insert derives front/back from the concept', 'fresh.front = front' in handler and 'fresh.back = back' in handler)

    print('\n%d checks, %d failures' % (len(checks), len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
