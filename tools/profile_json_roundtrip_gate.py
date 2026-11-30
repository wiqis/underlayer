#!/usr/bin/env python3
"""UI-7-01 / UI-7-04 gate: identity and notes survive quotes and UTF-8.

`/api/auth/me` used to append the display name into JSON without escaping, so
`O"Neil` produced an invalid document and the nav painted a real learner as
anonymous. This gate registers a learner whose name has BOTH a quote and CJK,
reads it back through the same JSON boundary the browser uses, and asserts an
exact round-trip. A note body with the same characters is checked through
/api/notes. Negative plants prove the old defects would fail these assertions.

The test inputs are written here as escape sequences, not literal non-ASCII, so
a PowerShell 5.1 pipe (OutputEncoding=us-ascii) cannot turn them into '?' before
the gate runs -- that pipe artifact was the real source of the round-7 report.

Usage: python3 tools/profile_json_roundtrip_gate.py [base-url]
Exit 0 all assertions hold, 1 failure, 2 bad usage.
"""
import json
import re
import sys
import time
import urllib.error
import urllib.request

BASE = sys.argv[1] if len(sys.argv) > 1 else 'http://localhost:9200'
TIMEOUT = 15
if not re.match(r'^https?://localhost(:\d+)?/?$', BASE):
    print('FAIL: profile_json_roundtrip_gate refuses a non-local target: %s' % BASE)
    sys.exit(2)

checks, failures = [], []


def check(name, cond, detail=''):
    checks.append(name)
    print(('  PASS  ' if cond else '  FAIL  ') + name + (('  -- ' + str(detail)[:160]) if detail else ''))
    if not cond:
        failures.append(name)


def call(path, method='GET', payload=None, token=None):
    data = json.dumps(payload, ensure_ascii=False).encode('utf-8') if payload is not None else None
    headers = {}
    if data:
        headers['Content-Type'] = 'application/json'
    if token:
        headers['Authorization'] = 'Bearer ' + token
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read()


def main():
    name = 'O"Neil ' + '\u6d4b\u8bd5\u7528\u6237'   # O"Neil 测试用户
    note = '\u6d4b\u8bd5 <script> "quoted" & \\'  # 测试 <script> "quoted" & \
    email = 'json-roundtrip-%d@test.dev' % time.time_ns()

    status, body = call('/api/auth/register', 'POST', {
        'email': email, 'password': 'AuditPass123!', 'display_name': name})
    check('register quoted+CJK display name', 200 <= status < 300, status)
    if not 200 <= status < 300:
        return 1
    token = json.loads(body).get('session_token')

    status, body = call('/api/auth/me', token=token)
    check('/api/auth/me is 200', status == 200, status)
    try:
        me = json.loads(body.decode('utf-8'))
        check('/api/auth/me is valid JSON (UI-7-01)', True)
    except Exception as exc:
        check('/api/auth/me is valid JSON (UI-7-01)', False, str(exc))
        return 1
    check('quoted+CJK name round-trips exactly (UI-7-01/04)',
          me.get('display_name') == name and me.get('name') == name,
          ascii(me.get('display_name')))
    check('no question-mark substitution in the identity (UI-7-04)',
          '?' not in me.get('display_name', ''), ascii(me.get('display_name')))

    status, body = call('/api/notes', 'POST', {
        'concept_id': 'bytes', 'course_id': 'elf', 'content': note, 'section_ref': ''}, token=token)
    check('note with CJK content is accepted', 200 <= status < 300, status)
    status, body = call('/api/notes', token=token)
    notes = json.loads(body.decode('utf-8'))
    mine = [n for n in notes if n.get('content') == note]
    check('CJK/quoted note body round-trips exactly (UI-7-04)', len(mine) == 1,
          [ascii(n.get('content')) for n in notes[:2]])

    # Negative plants: the old boundary built `{"name":"O"Neil ..."}` by raw
    # append; json.loads must reject it, and '?' substitution must not match.
    raw = '{"name":"' + name + '"}'
    try:
        json.loads(raw)
        planted = False
    except Exception:
        planted = True
    check('negative plant: unescaped quoted name would be invalid JSON', planted)
    check('negative plant: ? substitution would not round-trip',
          name.replace('\u6d4b', '?') != name)

    print('\n%d checks, %d failures' % (len(checks), len(failures)))
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
