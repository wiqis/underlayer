// underlayer_content — the tools row's styles.
//
// Its own tokens, for the same compiler-bug reason lesson_nav.ch and
// lesson_engagement_css.ch carry their own: css_cbi silently drops the second
// argument of var(), so `hsl(var(--card, 0 0% 100%))` emits as
// `hsl(var(--card))` and every colour on it is invalid on a page with no
// components theme -- which is every lesson page.  See the header comment in
// lesson_nav.ch, which measured it.
public namespace underlayer_content {

    public func render_lesson_tools_css(page : &mut HtmlPage) {
        #css {
            .ul-tools { max-width: 820px; margin: 0.5rem auto 0; padding: 0.5rem 1rem; border: 1px solid hsl(var(--border)); border-radius: 8px; background: hsl(var(--card)); font-family: system-ui, -apple-system, sans-serif; font-size: 0.85rem; color: hsl(var(--muted-foreground)); }
            .ul-tools[hidden] { display: none !important; }
            /* A revealed row with every chip and action still hidden paints an
               empty rounded bar (UI-3-08). The boot script adds this class only
               when there is nothing visible to show; the hidden attribute is
               left alone so the tools gate still measures the row. */
            .ul-tools.ul-tools-empty { display: none !important; }
            .ul-tools-standing { display: flex; flex-wrap: wrap; gap: 0.4rem; align-items: center; }
            .ul-tools-standing:empty { display: none; }
            .ul-tools-actions { display: flex; flex-wrap: wrap; gap: 0.4rem; align-items: center; margin-top: 0.5rem; }
            .ul-tools-actions[hidden] { display: none !important; }
            .ul-chip { padding: 0.15rem 0.55rem; border-radius: 9999px; border: 1px solid hsl(var(--border)); background: hsl(var(--muted)); color: hsl(var(--foreground)); font-size: 0.78rem; font-weight: 600; }
            .ul-chip[hidden] { display: none !important; }
            .ul-chip.streak { border-color: hsl(25 95% 60%); background: hsl(24 95% 93%); color: hsl(21 90% 32%); }
            .ul-chip.achieved { border-color: hsl(142 71% 45%); background: hsl(142 76% 96%); color: hsl(142 72% 29%); }
            .ul-chip-link { text-decoration: none; }
            .ul-chip-link:hover { text-decoration: underline; }
            .ul-tool { font: inherit; padding: 0.3rem 0.7rem; border: 1px solid hsl(var(--border)); border-radius: 6px; background: hsl(var(--card)); color: hsl(var(--foreground)); cursor: pointer; font-weight: 600; }
            .ul-tool:hover { background: hsl(var(--accent)); }
            .ul-tool-on { border-color: hsl(var(--brand-text)); background: hsl(217 40% 18%); color: hsl(214 95% 78%); }
            .ul-tool-primary { border-color: hsl(var(--brand-text)); background: hsl(var(--primary)); color: hsl(0 0% 100%); }
            .ul-tool-primary:hover { background: hsl(217 91% 55%); }
            .ul-tools-offline { margin: 0.4rem 0 0; font-size: 0.8rem; color: hsl(var(--muted-foreground)); }
            .ul-tools-offline[hidden] { display: none !important; }
            .ul-panel { margin-top: 0.6rem; padding-top: 0.6rem; border-top: 1px solid hsl(var(--border)); }
            .ul-panel[hidden] { display: none !important; }
            .ul-panel-label { display: block; font-size: 0.78rem; font-weight: 600; color: hsl(var(--foreground)); margin-bottom: 0.25rem; }
            .ul-field { width: 100%; box-sizing: border-box; padding: 0.5rem; border: 1px solid hsl(var(--border)); border-radius: 6px; font: inherit; background: hsl(var(--card)); color: hsl(var(--foreground)); resize: vertical; }
            .ul-panel-row { display: flex; align-items: center; gap: 0.6rem; flex-wrap: wrap; margin-top: 0.5rem; }
            .ul-panel-state { font-size: 0.8rem; }
            .ul-panel-state.saved { color: hsl(142 72% 29%); }
            .ul-panel-state.failed { color: hsl(0 72% 45%); }
            .ul-note-list { list-style: none; margin: 0.6rem 0 0; padding: 0; display: flex; flex-direction: column; gap: 0.4rem; }
            .ul-note-empty { color: hsl(var(--muted-foreground)); font-size: 0.85rem; padding: 0.35rem 0; }
            .ul-note-item { display: flex; align-items: flex-start; gap: 0.5rem; padding: 0.4rem 0.5rem; border: 1px solid hsl(var(--border)); border-radius: 6px; background: hsl(var(--muted)); }
            .ul-note-text-body { flex: 1 1 auto; white-space: pre-wrap; word-break: break-word; color: hsl(var(--foreground)); }
            .ul-note-edit, .ul-note-delete { font: inherit; font-size: 0.75rem; padding: 0.1rem 0.4rem; border: 1px solid hsl(var(--border)); border-radius: 4px; background: hsl(var(--card)); color: hsl(var(--foreground)); cursor: pointer; }
            .ul-note-delete { color: hsl(0 72% 45%); }
            @media (max-width: 640px) { .ul-tools { margin: 0.4rem 1rem 0 auto; } }
        }
    }

}