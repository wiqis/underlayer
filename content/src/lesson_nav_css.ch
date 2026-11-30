// underlayer_content — the nav's styles, in one place.
//
// WHY THE NAV OWNS ITS OWN `@media` RULES AND EVERY OTHER FILE OWNS NONE.
// Measured on the served HTML, 2026-10-03: seven files in web/src carried their
// own copy of the navbar stylesheet, and six of those copies ended in a rule
// that made the product unreachable on a laptop:
//
//     @media (max-width: 1300px) {
//         .nav-links { display: none; position: absolute; ... }
//         .nav-links.open { display: flex; }
//         .hamburger { display: block; }
//     }
//
// There is no `.hamburger` element in the markup and no script ever added
// `.open`, so between 769px and 1300px -- a 1280x800 laptop, the most common
// shape there is -- the entire fourteen-link nav rendered as nothing and left
// the brand and the theme toggle floating alone.  tests/src/page_html_test.ch
// called this covered: `test_home_page_has_hamburger_menu` asserts the string
// "hamburger" is in the body, and it was matching the dead CSS rule, not a
// button.  A test that passes on the absence of the thing it tests.
//
// So the responsive behaviour is HERE, next to the markup it belongs to, and
// it is written against a button that exists.  The page-level copies were
// removed; the nav is one component and it is styled once.
//
// THE `--nav-*` TOKENS, and why not the theme's.  See the header comment in
// lesson_nav.ch: css_cbi silently drops a `var(--x, fallback)` second
// argument, so a fallback would emit an undefined colour on exactly the 398
// lesson pages that have no components theme.  The tokens are therefore
// declared here on `:root` and on `.dark`, carrying the same values.
//
// THE FOCUS RING.  Every interactive element in this component gets an
// explicit `:focus-visible` ring.  The UA default ring is suppressed by
// `outline: none` in several of the page stylesheets this component is
// embedded in, and a nav whose links cannot be seen by a keyboard user is a
// nav that does not exist for them.  `outline-offset` keeps the ring off the
// text so the label stays readable while focused.
public namespace underlayer_content {

    // THE CHEVRONS ON THE DISCLOSURE ARE LITERAL CHARACTERS, NOT `\25BE` /
    // `\25B4` ESCAPES, and that is measured rather than preferred. The menu was
    // rendering the six characters `\25B4` in the header instead of an
    // up-pointing triangle. A standalone probe module, 2026-10-03:
    //
    //     source:  content: "▾"     ->  emits  content:'\25BE'    correct
    //     source:  content: "\25BE"  ->  emits  content:'\\25BE'   broken
    //
    // css_cbi WRITES the CSS escape when it sees the character and ESCAPES the
    // backslash when it sees one written by hand. A CSS escape is
    // backslash-plus-hex-digits; handed two backslashes the browser reads the
    // first as an escaped backslash and the remaining five as literal text,
    // which is exactly the string a reader saw.
    //
    // So: put the character in and let the macro encode it. A `#js` block cannot
    // take a non-ASCII byte at all; a `#css` block takes one and converts it,
    // and these two rules are the proof.
    //
    // tools/css_token_check.py fails on a hand-written escape in any `content:`
    // value, and on a doubled one in the served CSS, so this cannot come back.
    //
    // WHY `body { margin: 0 }` LIVES HERE, in the nav, and not on each page.
    // Measured 2026-10-03: twelve page stylesheets each set `margin: 0` in their
    // own `#css` block, and every page whose stylesheet did NOT inherited the
    // browser's default 8px body margin -- so the nav sat 8px in from the edge on
    // some pages and flush on others, and the sign-in gate showed a gutter all the
    // way round that read as a broken page rather than a centred card. The nav is
    // the one component every page in both layers renders, so it is the only place
    // a reset cannot be forgotten. The per-page rules are now redundant and
    // harmless: they say the same thing.
    //
    // The comment is ABOVE the `#css` block rather than inside it because
    // css_cbi stops at a line that is nothing but `}` -- the closing line of a
    // comment -- and treats the rest of the block as outside the macro. That is
    // the same reason lesson_nav.ch writes its two conditionals as early returns
    // instead of `@if`/`@else` inside the markup, and it cost one failed build to
    // find the second time.
    // THE BRAND TOKENS LIVE HERE because the nav is the one component on every
    // surface, lesson pages included. `html:root` specificity lets them win over
    // the components theme's defaults; the lesson pages have no theme at all,
    // so this is the only definition they get. No Inter font file exists in this
    // repo, so the family stays the existing system stack -- the SAME stack on
    // every page rather than one stack on lessons and another on /courses.
    public func render_site_nav_css(page : &mut HtmlPage) {
        #css {
            /* The HTML hidden attribute is one boolean, not a suggestion a
               page stylesheet may override. `.nav-link { display:inline-block }`
               below outranks the UA's `[hidden]` rule, which is exactly how a
               hidden fallback "Sign in" became visible a SECOND time on the
               404 page (UI-1-02 regression). One rule here, on the stylesheet
               every surface shares, makes hidden mean hidden everywhere. */
            [hidden] { display: none !important; }
            /* UI-6-02: --primary (11 100% 60%) is a FILL colour -- it is only
               3.14:1 on white and must never be used as text on a light surface.
               --brand-text is the orange FOREGROUND token: dark enough to clear
               AA on white/off-white, and bright enough on the dark surface. */
            /* --nav-ring colours ACTIVE NAV TEXT in Light, so it must be the
               brand FOREGROUND, not the 3.14:1 orange fill. Dark keeps the
               bright orange (the finder measured Dark as clean). */
            :root { --nav-card: 0 0% 100%; --nav-border: 240 5.9% 90%; --nav-fg: 240 10% 3.9%; --nav-muted: 240 3.8% 40%; --nav-accent: 11 100% 96%; --nav-accent-strong: 11 100% 90%; --nav-ring: 14 90% 38%; --brand-text: 14 90% 38%; }
            html:root { --background: 36 33% 98%; --foreground: 240 10% 3.9%; --card: 0 0% 100%; --card-foreground: 240 10% 3.9%; --primary: 11 100% 60%; --primary-foreground: 240 10% 10%; --accent: 11 100% 96%; --accent-foreground: 11 70% 34%; --muted: 240 4.8% 95.9%; --muted-foreground: 240 3.8% 40%; --border: 240 5.9% 90%; --ring: 11 100% 60%; --brand-text: 14 90% 38%; --font-sans: system-ui, -apple-system, 'Segoe UI', sans-serif; }
            html.dark { --primary: 11 100% 60%; --primary-foreground: 240 10% 10%; --ring: 11 100% 60%; --background: 240 10% 3.9%; --foreground: 0 0% 98%; --card: 240 10% 3.9%; --card-foreground: 0 0% 98%; --accent: 11 40% 18%; --accent-foreground: 11 100% 84%; --muted: 240 3.7% 15.9%; --muted-foreground: 240 5% 64.9%; --border: 240 3.7% 15.9%; --brand-text: 11 100% 72%; }
            .dark { --nav-card: 240 10% 3.9%; --nav-border: 240 3.7% 15.9%; --nav-fg: 0 0% 98%; --nav-muted: 240 5% 64.9%; --nav-accent: 11 40% 18%; --nav-accent-strong: 11 40% 24%; --nav-ring: 11 100% 60%; --brand-text: 11 100% 72%; }
            html body { margin: 0; font-family: var(--font-sans); font-size: 1rem; line-height: 1.6; }
            /* UI-6-07: white on the brand orange is 3.14:1. The skip link is
               the first Tab stop, so it must use the same dark ink as every
               other primary fill (UI-5-12). */
            .skip-link { position: absolute; top: -100%; left: 0; background: hsl(var(--primary)); color: hsl(var(--primary-foreground)); padding: 0.75rem 1.5rem; z-index: 200; font-weight: 600; text-decoration: none; border-radius: 0 0 8px 0; }
            .skip-link:focus { top: 0; }

            .navbar { background: hsl(var(--nav-card)); border-bottom: 1px solid hsl(var(--nav-border)); padding: 0.75rem 0; position: sticky; top: 0; z-index: 100; }
            .nav-inner { max-width: 1400px; margin: 0 auto; padding: 0 1.5rem; display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; row-gap: 0.5rem; column-gap: 1rem; position: relative; }
            .nav-brand { font-size: 1.25rem; font-weight: 700; color: hsl(var(--nav-fg)); text-decoration: none; flex: 0 0 auto; }
            .nav-brand:hover { color: hsl(var(--nav-ring)); text-decoration: none; }

            .nav-links { display: flex; flex-wrap: wrap; justify-content: center; align-items: center; gap: 0.25rem; flex: 0 1 auto; min-width: 0; }
            .nav-link { color: hsl(var(--nav-muted)); text-decoration: none; font-size: 0.9rem; font-weight: 500; padding: 0.5rem 0.7rem; border-radius: 6px; transition: color 0.15s, background-color 0.15s; white-space: nowrap; display: inline-block; cursor: pointer; }
            .nav-link:hover { color: hsl(var(--nav-fg)); background: hsl(var(--nav-accent)); text-decoration: none; }
            .nav-link.active, .nav-link[aria-current="page"] { color: hsl(var(--nav-ring)); background: hsl(var(--nav-ring) / 12%); font-weight: 600; }
            .nav-link:focus-visible, .nav-brand:focus-visible, .nav-toggle:focus-visible, .theme-toggle:focus-visible { outline: 2px solid hsl(var(--nav-ring)); outline-offset: 2px; }

            .nav-menu { position: relative; display: inline-block; }
            .nav-menu-summary { list-style: none; }
            .nav-menu-summary::-webkit-details-marker { display: none; }
            .nav-menu-summary::after { content: " ▾"; font-size: 0.75em; opacity: 0.7; }
            .nav-menu[open] .nav-menu-summary::after { content: " ▴"; }
            .nav-menu[data-active="true"] > .nav-menu-summary { color: hsl(var(--nav-ring)); background: hsl(var(--nav-ring) / 12%); font-weight: 600; }
            .nav-menu-panel { position: absolute; top: calc(100% + 0.35rem); right: 0; z-index: 120; min-width: 13rem; max-width: 100vw; box-sizing: border-box; overflow-x: hidden; padding: 0.35rem; background: hsl(var(--nav-card)); border: 1px solid hsl(var(--nav-border)); border-radius: 10px; box-shadow: 0 10px 24px -6px rgb(0 0 0 / 0.18); display: flex; flex-direction: column; }
            .nav-menu:not([open]) .nav-menu-panel { display: none !important; }
            .nav-menu-panel .nav-link { box-sizing: border-box; width: 100%; max-width: 100%; white-space: normal; text-align: left; }
            .nav-menu-rule { height: 1px; background: hsl(var(--nav-border)); margin: 0.35rem 0.4rem; }
            .nav-theme { border: 0; background: transparent; font: inherit; cursor: pointer; text-align: left; }

            .nav-right { display: flex; align-items: center; gap: 0.75rem; flex: 0 0 auto; }
            .theme-toggle { background: none; border: 1px solid hsl(var(--nav-border)); border-radius: 8px; padding: 0.5rem; cursor: pointer; font-size: 1.1rem; line-height: 1; color: inherit; }
            .theme-toggle:hover { background: hsl(var(--nav-accent)); }
            .theme-icon-dark { display: none; }
            .dark .theme-icon-light { display: none; }
            .dark .theme-icon-dark { display: inline; }

            .nav-toggle { display: none; align-items: center; gap: 0.5rem; background: hsl(var(--nav-card)); border: 1px solid hsl(var(--nav-border)); border-radius: 8px; padding: 0.5rem 0.7rem; font-size: 0.9rem; font-weight: 600; color: hsl(var(--nav-fg)); cursor: pointer; }
            .nav-toggle-bars { display: inline-block; position: relative; width: 1rem; height: 2px; background: currentColor; box-shadow: 0 -5px 0 currentColor, 0 5px 0 currentColor; }

            @media (max-width: 860px) {
                /* H15 — the brand layer's Inter stylesheet arrives late and
                   changes the nav's intrinsic height at narrow widths. Reserve
                   the post-font height here (in this repo, not brandlib) so the
                   lesson and footer do not jump when the font swaps. */
                .navbar { height: 61px; box-sizing: border-box; }
                .nav-inner { min-height: 60px; flex-wrap: nowrap; }
                .nav-brand { height: 60px; display: flex; align-items: center; margin-right: 0.6rem; flex-shrink: 0; white-space: nowrap; }
                /* A fixed 70px slot used to clip "Sign out" and let the Menu
                   pill overlap it (UI-3-01). Every control keeps its intrinsic
                   width and never shrinks below its label. */
                .nav-right { height: 60px; width: auto; justify-content: flex-end; gap: 0.5rem; flex: 0 0 auto; flex-shrink: 0; }
                .nav-identity { margin-left: 0.4rem; min-width: 0; gap: 0.35rem; }
                .ul-signin, .ul-signout, .nav-toggle { flex-shrink: 0; white-space: nowrap; }
                .nav-toggle { display: inline-flex; order: 3; }
                /* The open menu is an overlay, NOT a flex item. As a 100%-wide
                   flex child it pushed the header past innerWidth (UI-3-02);
                   anchoring it to the viewport keeps scrollWidth === innerWidth
                   and keeps every link on screen. */
                .nav-links { display: none; order: 4; flex-direction: column; align-items: stretch; justify-content: flex-start; gap: 0.15rem; }
                /* UI-5-10: the expanded More submenu used to create an
                   internal horizontal scrollbar. The panel is now clipped to
                   the viewport and its links wrap inside their box. */
                .nav-links.nav-open { display: flex; position: absolute; top: 100%; left: 0; right: 0; width: 100%; max-width: 100vw; box-sizing: border-box; z-index: 130; padding: 0.5rem 1rem 0.75rem; overflow-y: auto; overflow-x: hidden; max-width: 100%; max-height: calc(100vh - 61px); background: hsl(var(--nav-card)); border-bottom: 1px solid hsl(var(--nav-border)); }
                .nav-link { padding: 0.65rem 0.7rem; font-size: 0.95rem; flex-shrink: 0; }
                .nav-menu-panel { position: static; min-width: 0; width: 100%; box-sizing: border-box; overflow-x: hidden; border: none; box-shadow: none; padding: 0 0 0 0.5rem; margin-left: 0; border-left: 2px solid hsl(var(--nav-border)); border-radius: 0; }
                .nav-menu-panel .nav-link { box-sizing: border-box; width: 100%; max-width: 100%; white-space: normal; padding-right: 0.5rem; margin-left: 0; }
                .nav-menu-summary::after { content: " ▾"; }
                .nav-menu[open] .nav-menu-summary::after { content: " ▴"; }
            }
            @media (max-width: 640px) {
                /* Replace the name with a compact initials chip; the full name
                   stays in the title and in the accessible name. */
                .nav-identity .ul-signed-in { font-size: 0; width: 2.25rem; height: 2.25rem; min-height: 0; padding: 0; border-radius: 50%; background: hsl(var(--nav-accent)); color: hsl(var(--nav-fg)); display: inline-flex; align-items: center; justify-content: center; }
                .nav-identity .ul-signed-in::after { content: attr(data-initials); font-size: 0.75rem; font-weight: 700; }
                .ul-signout { font-size: 0.75rem; padding: 0.45rem 0.5rem; }
            }
            @media (max-width: 420px) {
                .nav-inner { padding: 0 1rem; }
                .nav-brand { font-size: 1.1rem; margin-right: 0.35rem; }
                .nav-right { gap: 0.35rem; }
            }

            @media (prefers-reduced-motion: reduce) {
                .nav-link { transition: none; }
            }
        }
    }

}