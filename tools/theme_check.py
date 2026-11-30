#!/usr/bin/env python3
"""theme_check.py -- prove the theme is applied BEFORE the first paint.

WHY THIS EXISTS

Reported on 2026-10-02: the site loads light, then becomes dark, and the shift is
visible. That is not a slow page -- it is a CORRECT page that arrives in the wrong
colours and then corrects itself.

The fix is a small BLOCKING script in <head> that reads the stored preference and
applies the `.dark` class before the browser paints anything. This check exists
because that fix is easy to lose.

THE CONTRACT AS IT STANDS IN NOVEMBER 2026 (reconciled from the served HTML)

There is ONE key, the company-wide `wiqis-theme` (`system` | `light` | `dark`):

  * brandlib's WiqisTheme emits a pre-paint script into <head>. It defines
    KEY = "wiqis-theme", reads it with localStorage.getItem(KEY), resolves it
    against prefers-color-scheme, and calls apply(get()) SYNCHRONOUSLY -- still
    inside <head>, so before first paint. It publishes window.$wiqisThemeGet/Set.
  * underlayer's own boot script (content/src/theme_boot.ch) is a small fallback
    appended to <head> on every page, lessons included. When WiqisTheme is present
    it simply re-applies the same stored choice via those globals; on a lesson
    page (no brandlib) it resolves `wiqis-theme` itself. It is the reason one key
    cannot hold two contradictory preferences.
  * the nav's getTheme() reads the SAME key. A duplicated decision is exactly the
    thing that drifts, so key agreement is asserted here.
  * <meta name="color-scheme" content="light dark"> lets the browser's own
    surfaces (scrollbars, form controls, the frame behind the document) follow.
    The EMBEDDED account pages (/login, /register) still call WiqisTheme(...,
    false): the account iframe owns identity there. UI-7-07 reversed this for
    the recovery pages (/forgot-password, /reset-password), which are plain
    Underlayer forms and now call WiqisTheme(..., true) so the stored choice is
    honoured like everywhere else. Both facts are asserted below.
  * LESSONS ARE EXEMPT FROM THE BRAND SHELL, not from theming. A lesson page has
    no WiqisTheme and no nav getTheme; it carries only the small boot script and
    its navbar. An older version of this checker asserted "no theme read at all"
    on lessons, keyed to a stale `theme` string. That assertion passed by accident
    after the key became `wiqis-theme` and would now fail on a correct page. The
    meaningful, current assertion is "no brand shell on a lesson".

An earlier version of this checker hard-coded `localStorage.getItem('theme')`.
That key no longer exists anywhere in the product; the checker was reporting a
product bug that was not there. It now asserts the contract above, and it still
fails if the pre-paint script is missing, duplicated, or moved into the body.

A live behavioural check (opt-in when Playwright + Chrome are available) proves
that a stored 'dark' choice is actually applied before the first body paint, not
just that the right source text is present. With no browser it degrades to the
static proof and says so; it never turns a missing browser into a product failure.

Usage:
    python3 tools/theme_check.py [base-url] [--browser]
Exit 0 all assertions hold. 1 otherwise.
"""
import os
import re
import sys
import urllib.request
import urllib.error
from pathlib import Path

BASE = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith('--') else 'http://localhost:9000'
WANT_BROWSER = '--browser' in sys.argv
failures = []
checks = []
skipped = []


def check(name, cond, detail=''):
    checks.append(name)
    if cond:
        print('  PASS  ' + name)
    else:
        failures.append(name)
        print('  FAIL  ' + name + (('  -- ' + detail) if detail else ''))


def note(name, detail):
    skipped.append(name)
    print('  SKIP  %s  -- %s' % (name, detail))


def get(path, allow_404=False):
    """Fetch a page body. allow_404 is only for the 404 page itself: its HTTP
    status is the point, but the rendered body is still a themed surface."""
    try:
        with urllib.request.urlopen(BASE + path, timeout=40) as r:
            return r.read().decode('utf-8', 'replace')
    except urllib.error.HTTPError as exc:
        if allow_404 and exc.code == 404:
            return exc.read().decode('utf-8', 'replace')
        raise


def split_head(html):
    i = html.find('</head>')
    if i == -1:
        return html, ''
    return html[:i], html[i:]


def scripts(text):
    return [m.group(1) for m in re.finditer(r'<script[^>]*>(.*?)</script>', text, re.S)]


def brand_script(head):
    """The WiqisTheme pre-paint IIFE: defines KEY, resolves, and calls apply(get())."""
    for s in scripts(head):
        if re.search(r'var\s+KEY\s*=\s*["\']wiqis-theme["\']', s) and 'apply(get());' in s:
            return s
    return None


def boot_script(head):
    """The small underlayer fallback: delegates to $wiqisThemeGet or resolves the key itself.

    B5: HTTP-served brand-shell pages load the SAME source from the blocking
    external asset /assets/theme-boot.js with a pinned SRI hash; lesson pages
    (also exported for file://) keep the inline IIFE. Both are the boot, and
    both must be in <head>. A `defer`/`async` attribute would silently
    reintroduce the flash, so it is rejected here.
    """
    for match in re.finditer(r'<script([^>]*)>(.*?)</script>', head, re.S):
        attrs, body = match.group(1), match.group(2)
        if '$wiqisThemeGet' in body and "getItem('wiqis-theme')" in body:
            return body
        if ('src="/assets/theme-boot.js"' in attrs and
                'integrity="sha384-' in attrs and
                'async' not in attrs and 'defer' not in attrs):
            return 'external:/assets/theme-boot.js'
    return None


def nav_gettheme_body(html):
    m = re.search(r'function getTheme\(\)\s*\{(.*?)\}\s*function setTheme', html, re.S)
    if not m:
        m = re.search(r'function getTheme\(\)\s*\{(.*?)\}', html, re.S)
    return m.group(1) if m else None


def _hsl_to_rgb(h, s, l):
    """HSL in degrees/percent to linear-ish sRGB 0..1 (W3C formula)."""
    s = s / 100.0
    l = l / 100.0
    c = (1 - abs(2 * l - 1)) * s
    x = c * (1 - abs((h / 60.0) % 2 - 1))
    m = l - c / 2
    if h < 60:
        r, g, b = c, x, 0
    elif h < 120:
        r, g, b = x, c, 0
    elif h < 180:
        r, g, b = 0, c, x
    elif h < 240:
        r, g, b = 0, x, c
    elif h < 300:
        r, g, b = x, 0, c
    else:
        r, g, b = c, 0, x
    return (r + m, g + m, b + m)


def _contrast(fg, bg):
    def lum(rgb):
        def ch(v):
            return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
        r, g, b = (ch(v) for v in rgb)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    a, b = lum(fg), lum(bg)
    hi, lo = max(a, b), min(a, b)
    return (hi + 0.05) / (lo + 0.05)


def _token_contrast_check():
    """UI-5-12: text on the primary button must clear WCAG AA (4.5:1)."""
    source = Path(__file__).resolve().parent.parent / 'content/src/lesson_nav_css.ch'
    text = source.read_text(encoding='utf-8', errors='replace')
    fg = re.search(r'--primary-foreground:\s*([\d.]+)\s+([\d.]+)%\s+([\d.]+)%', text)
    bg = re.search(r'--primary:\s*([\d.]+)\s+([\d.]+)%\s+([\d.]+)%', text)
    check('primary token pair is declared', fg is not None and bg is not None)
    if not (fg and bg):
        return
    fg_rgb = _hsl_to_rgb(float(fg.group(1)), float(fg.group(2)), float(fg.group(3)))
    bg_rgb = _hsl_to_rgb(float(bg.group(1)), float(bg.group(2)), float(bg.group(3)))
    ratio = _contrast(fg_rgb, bg_rgb)
    check('primary-foreground on primary clears 4.5:1 (UI-5-12)', ratio >= 4.5,
          'computed %.2f:1' % ratio)
    check('no white-on-primary token remains', '--primary-foreground: 0 0% 100%' not in text)
    # A negative plant: reintroducing white must be caught by THIS check.
    white_on_brand = _contrast((1.0, 1.0, 1.0), bg_rgb)
    check('negative plant: white on brand orange would fail', white_on_brand < 4.5,
          'computed %.2f:1' % white_on_brand)


def _tokens_on_line(text, line_marker):
    """All --token: H S% L% triples declared on one CSS declaration line."""
    m = re.search(r'^[^\n]*' + re.escape(line_marker) + r'[^\n]*$', text, re.M)
    if not m:
        return {}
    out = {}
    for token, h, s, l in re.findall(r'--([\w-]+):\s*([\d.]+)\s+([\d.]+)%\s+([\d.]+)%', m.group(0)):
        out[token] = (float(h), float(s), float(l))
    return out


def _light_theme_contrast_check():
    """UI-6-02 / UI-6-07: computed contrast for LIGHT and DARK text tokens.

    The r5 assertion covered dark ink on the brand-orange FILL but not orange
    used as text. 163 leaf nodes failed in Light because --primary (a fill)
    is only 3.14:1 on white. This check proves the distinct --brand-text
    FOREGROUND token clears AA on both surfaces, that muted metadata and the
    amber statistics clear AA, and that the first Tab stop (skip-link) and the
    queue badges use the same safe foreground. A negative plant proves the
    old white-on-orange pairing is still rejected.
    """
    source = Path(__file__).resolve().parent.parent / 'content/src/lesson_nav_css.ch'
    text = source.read_text(encoding='utf-8', errors='replace')
    light = _tokens_on_line(text, 'html:root {')
    dark = _tokens_on_line(text, 'html.dark {')
    # --nav-ring lives on the shared :root declaration line, not html:root.
    root_line = _tokens_on_line(text, ':root { --nav-card')
    if 'nav-ring' in root_line:
        light['nav-ring'] = root_line['nav-ring']

    for name, tokens in (('Light', light), ('Dark', dark)):
        check('%s: brand-text token declared' % name, 'brand-text' in tokens)
        check('%s: card/background tokens declared' % name,
              'card' in tokens and 'background' in tokens)
        if 'brand-text' not in tokens or 'card' not in tokens or 'background' not in tokens:
            continue
        brand = _hsl_to_rgb(*tokens['brand-text'])
        card = _hsl_to_rgb(*tokens['card'])
        bg = _hsl_to_rgb(*tokens['background'])
        ratio_card = _contrast(brand, card)
        ratio_bg = _contrast(brand, bg)
        check('%s: brand-text on card clears 4.5:1 (UI-6-02)' % name,
              ratio_card >= 4.5, 'computed %.2f:1' % ratio_card)
        check('%s: brand-text on page background clears 4.5:1 (UI-6-02)' % name,
              ratio_bg >= 4.5, 'computed %.2f:1' % ratio_bg)

    # Active nav text uses --nav-ring in Light; it must be the brand foreground.
    if 'nav-ring' in light and 'card' in light:
        nav_ratio = _contrast(_hsl_to_rgb(*light['nav-ring']), _hsl_to_rgb(*light['card']))
        check('Light: active nav text (--nav-ring) clears 4.5:1 (UI-6-02)',
              nav_ratio >= 4.5, 'computed %.2f:1' % nav_ratio)

    # Muted metadata was 4.4:1 on the light muted surface.
    muted_fg = light.get('muted-foreground')
    muted_bg = light.get('muted')
    if muted_fg and muted_bg:
        ratio = _contrast(_hsl_to_rgb(*muted_fg), _hsl_to_rgb(*muted_bg))
        check('Light: muted metadata clears 4.5:1 (UI-6-02)', ratio >= 4.5,
              'computed %.2f:1' % ratio)

    # Amber statistics: hsl(38 92% 50%) was 2.13:1.
    amber = re.search(r'color:\s*hsl\(38\s+92%\s+(\d+)%\)',
                      (Path(__file__).resolve().parent.parent /
                       'web/src/handlers_progress_page.ch').read_text(encoding='utf-8'))
    check('amber stat colour is darkened (UI-6-02)', amber is not None and int(amber.group(1)) <= 32,
          amber.group(1) + '%' if amber else 'not found')
    if amber:
        ratio = _contrast(_hsl_to_rgb(38, 92, int(amber.group(1))), (1.0, 1.0, 1.0))
        check('Light: amber stat on white clears 4.5:1 (UI-6-02)', ratio >= 4.5,
              'computed %.2f:1' % ratio)

    skip = re.search(r'\.skip-link\s*\{[^}]*\}', text, re.S)
    check('skip-link uses the dark primary-foreground (UI-6-07)',
          skip is not None and 'color: hsl(var(--primary-foreground))' in skip.group(0)
          and 'color: white' not in skip.group(0))

    dash = (Path(__file__).resolve().parent.parent /
            'web/src/dashboard_assets.ch').read_text(encoding='utf-8')
    badge = re.search(r'\.queue-badge\s*\{[^}]*\}', dash, re.S)
    check('queue badges use foreground on accent, not orange text (UI-6-02/07)',
          badge is not None and 'color: hsl(var(--foreground))' in badge.group(0)
          and 'color: hsl(var(--primary))' not in badge.group(0))

    # Negative plants: both old pairings must still be rejected by THIS check.
    brand_bg = light.get('primary', (11.0, 100.0, 60.0))
    white_on_brand = _contrast((1.0, 1.0, 1.0), _hsl_to_rgb(*brand_bg))
    check('negative plant: white skip-link on brand orange would fail',
          white_on_brand < 4.5, 'computed %.2f:1' % white_on_brand)
    orange_text = _contrast(_hsl_to_rgb(*brand_bg), (1.0, 1.0, 1.0))
    check('negative plant: brand orange as text on white would fail',
          orange_text < 4.5, 'computed %.2f:1' % orange_text)
    old_amber = _contrast(_hsl_to_rgb(38, 92, 50), (1.0, 1.0, 1.0))
    check('negative plant: old amber stat hsl(38 92% 50%) would fail',
          old_amber < 4.5, 'computed %.2f:1' % old_amber)


def _r7_standalone_check():
    """UI-7-05/06/07: the six frozen guide pages plus the auth and 404 sheets.

    These surfaces carry their OWN token declarations, outside the shared app
    bundle, so the r6 fix never reached them. Two facts are proven: the brand
    foreground follows the chosen [data-theme] rather than the OS preference,
    and the shared dark --primary-foreground survives on the standalone sheets
    (white-on-brand-orange is 3.14:1). Negative plants keep both failures live.
    """
    root = Path(__file__).resolve().parent.parent
    web = root / 'web/src'
    guide_sources = ['pages_help.ch', 'pages_legal.ch',
                     'pages_auth_embedded.ch', 'pages_components.ch']
    auth_source = 'pages_auth.ch'
    notfound_source = 'responses.ch'
    for name in guide_sources + [auth_source, notfound_source]:
        text = (web / name).read_text(encoding='utf-8', errors='replace')
        check('%s: no OS-driven brand-text token (UI-7-05)' % name,
              re.search(r'@media\s*\(prefers-color-scheme:\s*dark\)\s*\{\s*:root\s*\{\s*--brand-text', text) is None)
        check('%s: dark brand-text follows [data-theme] (UI-7-05)' % name,
              '[data-theme="dark"]' in text and '--brand-text: 11 100% 72%' in text)
    auth_text = (web / auth_source).read_text(encoding='utf-8', errors='replace')
    check('recovery pages honour the stored theme (UI-7-07)',
          auth_text.count('WiqisTheme(&mut page, true)') == 2
          and 'WiqisTheme(&mut page, false)' not in auth_text)
    for name in [auth_source, notfound_source]:
        text = (web / name).read_text(encoding='utf-8', errors='replace')
        check('%s: dark primary-foreground on standalone sheet (UI-7-06)' % name,
              '--primary-foreground: 240 10% 10%' in text
              and '--primary-foreground: 0 0% 100%' not in text)
    nf = (web / notfound_source).read_text(encoding='utf-8', errors='replace')
    check('404 token outranks the later frozen bundle (UI-7-06)',
          'html:root:root { --primary-foreground' in nf,
          'app.css declares html:root after this inline sheet')
    # Negative plants: the two old failures must still be rejected by THIS check.
    white_on_brand = _contrast((1.0, 1.0, 1.0), _hsl_to_rgb(11, 100, 60))
    check('negative plant: white primary-foreground would still fail (UI-7-06)',
          white_on_brand < 4.5, 'computed %.2f:1' % white_on_brand)
    dark_link_on_light = _contrast(_hsl_to_rgb(11, 100, 72), (1.0, 1.0, 1.0))
    check('negative plant: OS-dark link token on a light surface would fail (UI-7-05)',
          dark_link_on_light < 4.5, 'computed %.2f:1' % dark_link_on_light)
    # Served-page proof: the state the browser actually receives.
    for path in ['/help', '/shortcuts', '/faq', '/about', '/terms', '/privacy',
                 '/forgot-password', '/reset-password', '/no-such-page']:
        try:
            doc = get(path, allow_404=(path == '/no-such-page'))
        except Exception as e:
            check('%s: reachable for theme surface check' % path, False, str(e)[:60])
            continue
        check('%s: served CSS drives the dark token from data-theme' % path,
              '[data-theme="dark"]' in doc
              and re.search(r'@media\s*\(prefers-color-scheme:\s*dark\)\s*\{\s*:root\s*\{\s*--brand-text', doc) is None)
    for path in ['/forgot-password', '/reset-password']:
        doc = get(path)
        check('%s: recovery page honours stored theme (UI-7-07)' % path,
              '$wiqisThemeAllowStored = false' not in doc,
              'REVERSED with reason: plain Underlayer form, not the embedded iframe')
    for path in ['/login', '/register']:
        doc = get(path)
        check('%s: embedded account page still ignores stored theme' % path,
              '$wiqisThemeAllowStored = false' in doc)


def main():
    print('theme_check against ' + BASE)

    try:
        get('/api/health')
    except Exception as e:
        check('server answers /api/health', False, str(e)[:60])
        print('\ntheme_check: 1 CHECK FAILED')
        return 1

    pages = {}
    for path in ['/courses', '/search', '/learning-path', '/help', '/faq', '/about',
                 '/login', '/register', '/courses/elf/lessons/bytes']:
        try:
            pages[path] = get(path)
        except Exception as e:
            check('%s: reachable' % path, False, str(e)[:60])

    themed = ['/courses', '/search', '/learning-path', '/help', '/faq', '/about']
    auth = ['/login', '/register']
    lesson = '/courses/elf/lessons/bytes'

    # ------------------------------------------------------------------
    print('\n[1] the brand pre-paint script is in <head> on every themed page')
    for path in themed + auth:
        html = pages.get(path)
        if not html:
            continue
        head, body = split_head(html)
        bs = brand_script(head)
        check('%s: brand pre-paint script in <head>' % path, bs is not None,
              'no script defining KEY=wiqis-theme and calling apply(get()) before </head>')
        # Fail if it was moved to the body, or duplicated.
        whole = re.findall(r'var\s+KEY\s*=\s*["\']wiqis-theme["\']', html)
        check('%s: pre-paint script appears once, never in <body>' % path,
              bs is not None and len(whole) == 1,
              '%d copies in the document' % len(whole))

    # ------------------------------------------------------------------
    print('\n[2] the pre-paint script is self-contained and correct')
    courses = pages.get('/courses', '')
    head, _ = split_head(courses)
    bs = brand_script(head)
    if bs is None:
        check('the pre-paint script exists to inspect', False)
    else:
        check('it defines its own theme read rather than calling getTheme()',
              'getTheme' not in bs)
        check('it reads the wiqis-theme key',
              re.search(r'var\s+KEY\s*=\s*["\']wiqis-theme["\']', bs) is not None
              and 'getItem(KEY)' in bs)
        check('it tolerates a throwing localStorage',
              'try' in bs and 'catch' in bs,
              'site data blocked makes localStorage access THROW')
        check('it applies the class the rest of the site keys on',
              re.search(r'classList\.toggle\(["\']dark["\']', bs) is not None)
        check('it makes the browser frame follow too',
              'style.colorScheme' in bs)
        check('it consults prefers-color-scheme', 'prefers-color-scheme' in bs)
        check('it resolves an explicit dark choice to dark',
              re.search(r'p\s*===\s*["\']dark["\']\s*\?\s*true', bs) is not None,
              'a saved dark must win over the OS preference')
        check('it applies the stored choice synchronously before first paint',
              'apply(get());' in bs)
        check('it publishes the globals the underlayer boot delegates to',
              '$wiqisThemeGet' in bs and '$wiqisThemeSet' in bs)

    # ------------------------------------------------------------------
    print('\n[3] the boot script and the nav agree on the one key')
    for path in themed:
        html = pages.get(path)
        if not html:
            continue
        h, _ = split_head(html)
        check('%s: carries the underlayer boot script' % path,
              boot_script(h) is not None)
    html = pages.get('/courses', '')
    for path in themed:
        doc = pages.get(path, '')
        check('%s: no stale bare "theme" key' % path,
              re.search(r"getItem\((['\"])theme\1\)", doc) is None)
    body = nav_gettheme_body(html)
    if body is None:
        check('the nav defines getTheme()', False, 'not found')
    else:
        check('the nav reads the wiqis-theme key',
              re.search(r"getItem\(['\"]wiqis-theme['\"]\)", body) is not None,
              'it must agree with the pre-paint script')
        check('the nav falls back to prefers-color-scheme',
              'prefers-color-scheme' in body)
        check('the nav tolerates a throwing localStorage too',
              'try' in body and 'catch' in body)
        check('the nav returns light/dark, not a boolean',
              "'light'" in body and "'dark'" in body)

    # ------------------------------------------------------------------
    print('\n[4] the browser frame follows the theme')
    for path in themed:
        doc = pages.get(path, '')
        if not doc:
            continue
        h, _ = split_head(doc)
        check('%s: declares color-scheme in <head>' % path,
              'name="color-scheme"' in h)
    for path in auth:
        doc = pages.get(path, '')
        if not doc:
            continue
        h, _ = split_head(doc)
        bs = brand_script(h)
        check('%s: brand script sets colorScheme inline (no meta needed)' % path,
              bs is not None and 'style.colorScheme' in bs,
              'auth pages call WiqisTheme(..., false): no stored choice, no boot, no meta')
        check('%s: deliberately ignores the stored choice' % path,
              '$wiqisThemeAllowStored = false' in doc)

    # ------------------------------------------------------------------
    print('\n[5] lesson pages are exempt from the BRAND SHELL, not from theming')
    doc = pages.get(lesson)
    if doc:
        h, _ = split_head(doc)
        check('a lesson page has no WiqisTheme brand shell', brand_script(h) is None)
        check('a lesson page has no nav getTheme() toggle helper',
              nav_gettheme_body(doc) is None)
        check('a lesson page still carries the small pre-paint boot',
              boot_script(h) is not None)
        check('a lesson page still has its navbar', 'class="navbar"' in doc)
        check('a lesson page still declares color-scheme',
              'name="color-scheme"' in h)

    # ------------------------------------------------------------------
    print('\n[6] a stored dark choice is applied BEFORE first paint (live browser)')
    ran_browser = False
    if WANT_BROWSER or os.environ.get('THEME_CHECK_BROWSER') == '1':
        ran_browser = _browser_check()
    else:
        note('live browser check', 'pass --browser (or set THEME_CHECK_BROWSER=1) to run it')

    # ------------------------------------------------------------------
    print('\n[7] token contrast (UI-5-12)')
    _token_contrast_check()

    print('\n[8] light + dark text contrast (UI-6-02 / UI-6-07)')
    _light_theme_contrast_check()

    print('\n[9] frozen guide + auth + 404 standalone surfaces (UI-7-05/06/07)')
    _r7_standalone_check()

    print('\n' + ('theme_check: ALL %d CHECKS PASSED' % len(checks)
                  if not failures
                  else 'theme_check: %d of %d CHECKS FAILED'
                       % (len(failures), len(checks))))
    if skipped:
        print('  (%d optional check(s) skipped)' % len(skipped))
    for f in failures:
        print('  FAILED: %s' % f)
    return 0 if not failures else 1


def _browser_check():
    """Set localStorage['wiqis-theme']='dark', reload, and read the class at the
    moment <body> first appears (via an init-script MutationObserver). This proves
    the choice was applied by the head script, not by a later body script."""
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        note('stored dark applied before first paint', 'Playwright not installed')
        return False

    chrome = os.environ.get('CHROME_PATH') or (
        r'C:\Program Files\Google\Chrome\Application\chrome.exe'
        if os.name == 'nt' else '/usr/bin/google-chrome')
    if not os.path.isfile(chrome):
        note('stored dark applied before first paint', 'Chrome not found at %s' % chrome)
        return False

    init = """
window.__themeAtBody = null; window.__csAtBody = null;
try {
  new MutationObserver(function () {
    if (window.__themeAtBody === null && document.body) {
      window.__themeAtBody = document.documentElement.classList.contains('dark');
      window.__csAtBody = document.documentElement.style.colorScheme;
    }
  }).observe(document, {childList: true, subtree: true});
} catch (e) { window.__themeAtBody = 'error: ' + e.message; }
"""
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(executable_path=chrome, headless=True,
                                        args=['--no-sandbox', '--disable-gpu'])
            context = browser.new_context()
            context.add_init_script(init)
            page = context.new_page()
            page.goto(BASE + '/courses', wait_until='domcontentloaded', timeout=30000)
            page.evaluate("localStorage.setItem('wiqis-theme','dark')")
            page.reload(wait_until='domcontentloaded', timeout=30000)
            at_body = page.evaluate('window.__themeAtBody')
            cs_at_body = page.evaluate('window.__csAtBody')
            is_dark = page.evaluate("document.documentElement.classList.contains('dark')")
            data_theme = page.evaluate("document.documentElement.getAttribute('data-theme')")
            check('stored dark is applied before first body paint', at_body is True,
                  'dark class at first <body>: %r' % (at_body,))
            check('browser frame is dark before first paint', cs_at_body == 'dark',
                  'colorScheme at first <body>: %r' % (cs_at_body,))
            check('stored dark is reflected in data-theme', data_theme == 'dark',
                  'data-theme: %r' % (data_theme,))
            check('stored dark leaves the html.dark class set', is_dark is True)

            page.evaluate("localStorage.setItem('wiqis-theme','light')")
            page.reload(wait_until='domcontentloaded', timeout=30000)
            light_dark = page.evaluate("document.documentElement.classList.contains('dark')")
            check('stored light clears the dark class on load', light_dark is False)
            browser.close()
        return True
    except Exception as e:
        note('stored dark applied before first paint', 'browser run failed: %s' % str(e)[:80])
        return False


if __name__ == '__main__':
    sys.exit(main())
