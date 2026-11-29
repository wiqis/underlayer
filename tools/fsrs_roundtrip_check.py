#!/usr/bin/env python3
"""FSRS settings round-trip gate (UI-3-04 / UI-3-05).

Verifies, against a LOCAL server only:

  1. Every offered retention value, including 0.95, can be saved through
     POST /api/fsrs/params and is reported by GET /api/review/due.
  2. The exact pretty-printed object emitted by GET /api/fsrs/export can be
     pasted unchanged into POST /api/fsrs/import and comes back identical.
  3. Negative plants (out-of-range retention, malformed document) are refused.

stdlib only; every request has an explicit timeout; no shell is used. The
server origin must be localhost/127.0.0.1 -- this gate refuses production.
"""
import argparse
import http.cookiejar
import json
import sys
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_BASE = 'http://localhost:9200'
TIMEOUT = 10


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--base', default=DEFAULT_BASE)
    ap.add_argument('--email', default='ui-audit-45105@test.dev')
    ap.add_argument('--password', default='AuditPass123!')
    args = ap.parse_args()

    parsed = urllib.parse.urlparse(args.base)
    if parsed.scheme != 'http' or parsed.hostname not in ('localhost', '127.0.0.1'):
        print('fsrs_roundtrip_check: REFUSING non-local target %r' % args.base)
        return 2

    failures = []
    checks = []

    def check(ok, label):
        checks.append((ok, label))
        print(('  OK   ' if ok else '  FAIL ') + label)
        if not ok:
            failures.append(label)

    cj = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))

    def call(path, method='GET', payload=None, expect=200):
        data = None if payload is None else json.dumps(payload).encode('utf-8')
        headers = {'Content-Type': 'application/json'} if data is not None else {}
        req = urllib.request.Request(args.base + path, data=data, headers=headers, method=method)
        try:
            with opener.open(req, timeout=TIMEOUT) as resp:
                status, body = resp.status, resp.read().decode('utf-8')
        except urllib.error.HTTPError as exc:
            status, body = exc.code, exc.read().decode('utf-8')
        try:
            parsed_body = json.loads(body)
        except ValueError:
            parsed_body = {'error': body[:200]}
        if status != expect:
            print('    http %s (expected %s): %s' % (status, expect, str(parsed_body)[:180]))
        return status, parsed_body

    status, _ = call('/api/auth/login', 'POST',
                     {'email': args.email, 'password': args.password})
    if status != 200:
        print('fsrs_roundtrip_check: local login failed (status %s)' % status)
        return 2

    status, exported = call('/api/fsrs/export')
    check(status == 200 and isinstance(exported.get('w'), list)
          and len(exported['w']) >= 3, 'export emits an object with an Anki weights array')
    if status != 200:
        return 1
    original_retention = exported.get('target_retention', 0.9)
    original_cap = exported.get('daily_review_cap', 20)

    try:
        # UI-3-04: the offered upper bound must actually be accepted.
        for value in ('0.80', '0.90', '0.95'):
            st, doc = call('/api/fsrs/params?target_retention=%s&daily_review_cap=20' % value, 'POST')
            check(st == 200, 'POST /api/fsrs/params accepts %s' % value)
            due_st, due = call('/api/review/due?course_id=elf&limit=1')
            got = float(due.get('target_retention', -1))
            check(due_st == 200 and abs(got - float(value)) < 0.0001,
                  'GET /api/review/due reports target_retention %s' % value)

        # UI-3-05: exact export text (pretty-printed, with spaces after the
        # colons) must import unchanged. This is the object the Settings UI
        # writes into its export box.
        status, exported_again = call('/api/fsrs/export')
        pretty = json.dumps(exported_again, indent=2)
        query = '/api/fsrs/import?weights=' + urllib.parse.quote(pretty, safe='')
        st, result = call(query, 'POST')
        params = result.get('params', {}) if isinstance(result, dict) else {}
        same_w = (isinstance(params.get('w'), list)
                  and len(params['w']) == len(exported_again['w'])
                  and all(abs(float(a) - float(b)) < 0.0001
                          for a, b in zip(params['w'], exported_again['w'])))
        check(st == 200 and same_w
              and abs(float(params.get('target_retention', -1)) - float(exported_again['target_retention'])) < 0.0001
              and int(params.get('daily_review_cap', -1)) == int(exported_again['daily_review_cap']),
              'export -> import -> params round-trip is identical')

        # Negative plants: the gate must still reject bad input.
        st, _ = call('/api/fsrs/import?weights=' + urllib.parse.quote(json.dumps({
            'w': exported_again['w'], 'target_retention': 0.99}), safe=''), 'POST', expect=400)
        check(st == 400, 'import rejects out-of-range retention 0.99')
        st, _ = call('/api/fsrs/import?weights=' + urllib.parse.quote('{"w": [', safe=''),
                     'POST', expect=400)
        check(st == 400, 'import rejects malformed JSON')
    finally:
        # Leave the throwaway learner as we found it.
        call('/api/fsrs/params?target_retention=%s&daily_review_cap=%s'
             % (original_retention, original_cap), 'POST')

    print('fsrs_roundtrip_check: %d checks, %d failures'
          % (len(checks), len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
