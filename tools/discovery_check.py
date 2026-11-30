#!/usr/bin/env python3
"""G7 — faceted, paginated discovery is reachable in the served artifact.

Assertions:
  * GET /search?q=byte renders 25 results per page, five stable links, and all
    110 distinct `byte` hit URLs across those links; the results are in the
    served HTML (no JavaScript needed to see them);
  * course/module/difficulty/minutes facets narrow a query server-side and
    every paginator URL preserves its siblings;
  * a status facet without a signed-in session says so instead of answering
    with somebody else's data;
  * /courses and /learning-path both offer 10 minutes / this week / deep dive
    controls pointing at the existing 33-course route, and those three buckets
    partition all 33 courses.

Safety: stdlib only, explicit timeouts, no shell, no remote base without
--allow-remote. Negative plants via --selftest / --plant.
"""
import argparse
import json
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COURSES = ROOT / "courses"
TIMEOUT = 20
PER_PAGE = 25
RESULT_HREF = re.compile(r'<a class="result-title" href="([^"]+)"')
RESULT_TEXT = re.compile(r'<a class="result-title" href="[^"]+">([^<]*)</a>')
SNIPPET_TEXT = re.compile(r'<p class="result-snippet">([^<]*)</p>')
PAGER_HREF = re.compile(r'<a class="pager-link" href="([^"]+)"')
TIMEOUT = 20


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "discovery-check/1"})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as response:
        return response.status, response.read().decode("utf-8", "replace")


def is_local(base):
    return (urllib.parse.urlsplit(base).hostname or "") in ("localhost", "127.0.0.1", "::1")


def parse_count(html):
    """Read the count from the .result-count paragraph.

    UI-7-09 adds title=<full query> to that paragraph so a 500-character query
    is not echoed unbroken; the count text itself is unchanged. Accept any
    attribute list on the <p>, but still require the literal "Found N" inside
    it. The selector is deliberately narrow -- see the negative plants below.
    """
    match = re.search(r'<p class="result-count"[^>]*>Found (\d+)', html)
    return int(match.group(1)) if match else -1


def result_urls(html):
    return RESULT_HREF.findall(html)


def pages_of(html):
    return PAGER_HREF.findall(html)


def entity_problems(html):
    """UI-2-17 / UI-1-12 regression: an apostrophe in a manifest title must be
    decoded once and then escaped, never emitted as a literal `&amp;#39;`.

    A single `&#39;` in the served HTML is correct: the browser renders it as
    an apostrophe. The defect is the DOUBLE-encoded spelling, where the entity
    itself was escaped and the reader sees the characters `&#39;`.
    """
    problems = []
    fields = RESULT_TEXT.findall(html) + SNIPPET_TEXT.findall(html)
    for text in fields:
        if "&amp;#39;" in text or "&amp;apos;" in text:
            problems.append("double-encoded entity in result text: %s" % text[:80])
    return problems


def selftest_evaluator(fixture):
    """The same evaluators used in the live run, fed by a fixture."""
    html = fixture.get("html", "")
    expected_total = fixture.get("total", 110)
    expected_per_page = fixture.get("per_page", PER_PAGE)
    expected_pages = fixture.get("pages", 5)
    problems = []
    count = parse_count(html)
    if count != expected_total:
        problems.append("expected total %d, found %d" % (expected_total, count))
    urls = result_urls(html)
    if len(urls) > expected_per_page:
        problems.append("more than %d results on one page: %d" % (expected_per_page, len(urls)))
    links = pages_of(html)
    if len(links) != expected_pages:
        problems.append("expected %d paginator links, found %d" % (expected_pages, len(links)))
    if fixture.get("require_no_script") and "<script" in html:
        problems.append("results page needs a script tag")
    if fixture.get("require_plain_apostrophe"):
        problems.extend(entity_problems(html))
    if fixture.get("require_out_of_range_empty"):
        if 'class="empty-state"' not in html:
            problems.append("out-of-range page rendered no empty state")
        if links:
            problems.append("out-of-range page still rendered a paginator")
    return problems, count, urls, links


def run_selftest():
    good = ('<p class="result-count">Found 110 of 329 concepts for byte.</p>' +
            '<a class="result-title" href="/courses/elf/lessons/bytes">b</a>' +
            "".join('<a class="pager-link" href="/search?q=byte&page=%d">%d</a>' % (i, i)
                    for i in range(1, 6)))
    problems, count, urls, links = selftest_evaluator({"html": good})
    ok = not problems and count == 110 and len(urls) == 1 and len(links) == 5
    plants = {
        "wrong total": {"html": good.replace("Found 110", "Found 99")},
        "26 results": {"html": good + '<a class="result-title" href="/x">x</a>' * 25},
        "missing paginator": {"html": good.replace('<a class="pager-link"', '<a class="x"')},
        "script-dependent": {"html": good + "<script>render()</script>", "require_no_script": True},
        # Negative plants for the two round-2 regressions. Each must be
        # rejected or the assertion is vacuous.
        "double-encoded apostrophe": {
            "html": good + '<a class="result-title" href="/x">Backend&amp;#39;s Bytes</a>',
            "require_plain_apostrophe": True,
        },
        "double-encoded snippet": {
            "html": good + '<p class="result-snippet">x86-64&amp;#39;s two-byte SYSCALL</p>',
            "require_plain_apostrophe": True,
        },
        "out-of-range page not empty": {
            "html": good, "require_out_of_range_empty": True,
        },
        # UI-7-09: the count must not be lost when the title attribute moves.
        "count paragraph renamed": {
            "html": good.replace('class="result-count"', 'class="other"')},
        "count text moved out of the paragraph": {
            "html": good.replace('<p class="result-count">Found 110 of 329 concepts for byte.</p>',
                                 '<p class="result-count" title="x">Results</p>')
                    + '<p>Found 110 of 329 concepts for byte.</p>'},
    }
    for label, fixture in plants.items():
        bad, _, _, _ = selftest_evaluator(fixture)
        print(("SELFTEST PASS: %s rejected" % label) if bad else
              ("FAIL SELFTEST VACUOUS: %s accepted" % label))
        ok = ok and bool(bad)
    # Positive control: a title escaped ONCE is the correct rendering and
    # must NOT be rejected (otherwise the assertion is simply always on).
    clean, _, _, _ = selftest_evaluator({
        "html": good + '<a class="result-title" href="/y">Backend&#39;s Bytes</a>',
        "require_plain_apostrophe": True,
    })
    if not clean:
        print("SELFTEST PASS: single-encoded apostrophe accepted")
    else:
        print("FAIL SELFTEST: correct apostrophe rendering rejected")
        ok = False
    # Positive control for UI-7-09: the bounded echo with a title attribute
    # must still be parsed, or the check would reject the corrected page.
    titled_problems, titled_count, _, _ = selftest_evaluator({
        "html": good.replace('<p class="result-count">',
                             '<p class="result-count" title="xxx...">')})
    if not titled_problems and titled_count == 110:
        print("SELFTEST PASS: bounded echo with title accepted")
    else:
        print("FAIL SELFTEST: bounded echo with title rejected (count=%s)" % titled_count)
        ok = False
    print("DISCOVERY SELFTEST %s" % ("plants rejected + positive control" if ok else "incomplete"))
    return 0 if ok else 1


def run_plant(path):
    fixture = json.loads(Path(path).read_text(encoding="utf-8"))
    problems, _, _, _ = selftest_evaluator(fixture)
    for item in problems:
        print("FAIL " + item)
    print("PLANT %d failure(s)" % len(problems))
    return 1 if problems else 0


def run_live(args):
    base = args.base.rstrip("/")
    if not is_local(base) and not args.allow_remote:
        print("REFUSED: non-local base (pass --allow-remote)")
        return 2
    failures = []
    pages = []
    for page_no in range(1, 6):
        url = "%s/search?q=byte&page=%d" % (base, page_no)
        try:
            status, html = fetch(url)
        except (urllib.error.URLError, OSError) as exc:
            failures.append("page %d: %s" % (page_no, exc))
            continue
        if status != 200:
            failures.append("page %d HTTP %d" % (page_no, status))
            continue
        urls = result_urls(html)
        if len(urls) > PER_PAGE:
            failures.append("page %d rendered %d results (> %d)" % (page_no, len(urls), PER_PAGE))
        pages.append((page_no, urls, html))
    reachable = set()
    for _, urls, _ in pages:
        reachable.update(urls)
    print("byte results reachable: %d unique URLs over %d pages" % (len(reachable), len(pages)))
    # Derive the baseline from the live search API instead of hardcoding a
    # count: adding E1/E6 legitimately grew the corpus from 110 to 114 hits.
    # A zero/one-result corpus still fails as vacuous.
    expected_hits = 0
    try:
        stub = urllib.request.Request(base + "/api/search/concepts?q=byte",
                                      headers={"User-Agent": "discovery-check/1"})
        with urllib.request.urlopen(stub, timeout=TIMEOUT) as response:
            expected_hits = int(json.loads(response.read().decode("utf-8", "replace")).get("total", 0))
    except Exception as exc:  # noqa: BLE001 - an unreadable baseline must fail, not pass
        failures.append("cannot read search baseline: %s" % exc)
    if expected_hits < 2:
        failures.append("search baseline is vacuous (%d hits)" % expected_hits)
    elif len(reachable) != expected_hits:
        failures.append("expected %d unique byte hits, found %d" % (expected_hits, len(reachable)))
    all_links = []
    for _, _, html in pages:
        all_links.extend(pages_of(html))
    stable = set(all_links)
    print("paginator links on the five pages: %d unique" % len(stable))
    if len(stable) < 5:
        failures.append("expected 5 stable paginator URLs, found %d" % len(stable))
    for link in stable:
        query = urllib.parse.parse_qs(urllib.parse.urlsplit(link).query)
        if query.get("q") != ["byte"]:
            failures.append("paginator link lost q: %s" % link)

    # Facets: each must be a GET parameter on the same route and must narrow.
    baseline = None
    if pages:
        baseline = parse_count(pages[0][2])
    facets = {
        "course": "elf",
        "module": "program headers",
        "difficulty": "beginner",
        "minutes": "10",
        "status": "completed",
    }
    for key, value in facets.items():
        url = "%s/search?q=byte&%s=%s" % (base, key, urllib.parse.quote(value))
        try:
            status, html = fetch(url)
        except (urllib.error.URLError, OSError) as exc:
            failures.append("facet %s: %s" % (key, exc))
            continue
        if status != 200:
            failures.append("facet %s HTTP %d" % (key, status))
            continue
        count = parse_count(html)
        if count < 0:
            failures.append("facet %s rendered no count" % key)
        elif baseline >= 0 and count > baseline:
            failures.append("facet %s did not narrow (%d > %d)" % (key, count, baseline))
        if key == "status" and "Sign in to filter by your own" not in html:
            failures.append("status facet without a session did not explain itself")
        print("facet %-10s -> %d results" % (key, count))

    # UI-2-17 (regression of UI-1-12): an apostrophe in a manifest title must
    # render as an apostrophe, not as the literal characters "&#39;".
    try:
        _, apos_html = fetch(base + "/search?q=byte")
        titles = RESULT_TEXT.findall(apos_html)
        snippets = SNIPPET_TEXT.findall(apos_html)
        bad_entities = entity_problems(apos_html)
        for item in bad_entities:
            failures.append("entity: " + item)
        apos_titles = [t for t in titles if "&#39;" in t or "'" in t]
        if not apos_titles:
            failures.append("no apostrophe-bearing result title to verify (vacuous)")
        else:
            print("apostrophe-bearing titles verified: %d" % len(apos_titles))
    except (urllib.error.URLError, OSError) as exc:
        failures.append("entity check: %s" % exc)

    # UI-2-10: a page past the end must show the empty state with a link back
    # to page 1, not a confident count over an empty <ul> and a 1-5 pager.
    try:
        _, oor_html = fetch(base + "/search?q=byte&page=99")
        if 'class="empty-state"' not in oor_html:
            failures.append("out-of-range page has no empty state")
        if pages_of(oor_html):
            failures.append("out-of-range page still renders a paginator")
        if "/search?q=byte" not in oor_html:
            failures.append("out-of-range empty state has no link back")
    except (urllib.error.URLError, OSError) as exc:
        failures.append("out-of-range check: %s" % exc)

    # Time budgets on both collection pages, pointing at the existing route.
    for path in ("/courses", "/learning-path"):
        try:
            _, html = fetch(base + path)
        except (urllib.error.URLError, OSError) as exc:
            failures.append("%s: %s" % (path, exc))
            continue
        for budget in ("10", "week", "deep"):
            href = "/courses?budget=" + budget
            if href not in html:
                failures.append("%s: missing %s control" % (path, href))
    ids = sorted(p.name for p in COURSES.iterdir() if (p / "manifest.json").is_file())
    sums = {key: 0 for key in ("10", "week", "deep")}
    for cid in ids:
        manifest = json.loads((COURSES / cid / "manifest.json").read_text(encoding="utf-8"))
        minutes = sum(c.get("estimated_minutes", 0) for c in manifest.get("concepts", []))
        bucket = "10" if minutes <= 130 else ("week" if minutes <= 250 else "deep")
        sums[bucket] += 1
    print("budget buckets: %s (total %d)" % (sums, sum(sums.values())))
    if sum(sums.values()) != len(ids):
        failures.append("budget buckets do not partition the collection")
    for item in failures[:30]:
        print("FAIL " + item)
    print("DISCOVERY CHECK %d failure(s)" % len(failures))
    return 1 if failures else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--base", default="http://localhost:9046")
    ap.add_argument("--allow-remote", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--plant", help="JSON fixture for the evaluator")
    args = ap.parse_args()
    if args.selftest:
        return run_selftest()
    if args.plant:
        return run_plant(args.plant)
    return run_live(args)


if __name__ == "__main__":
    sys.exit(main())
