// underlayer_content — the strip's styles.
//
// Its own tokens, for the same reason lesson_nav.ch has its own: the css_cbi
// pipeline silently drops the second argument of var(), so
// `hsl(var(--card, 0 0% 100%))` emits as `hsl(var(--card))` and the colours
// are invalid on a page that has no theme -- which is every lesson page.  See
// the header comment in lesson_nav.ch, which measured it.
public namespace underlayer_content {

    public func render_lesson_engagement_css(page : &mut HtmlPage) {
        #css {
            /* The strip is visible again in Deep dive, where the dark theme is
               active. Hardcoded light greys used to paint a white ribbon and a
               second white bar into that dark page. Fleet tokens flip with the
               theme, so the full reference reads on the same surface as the
               guided journey. */
            .ul-progress { max-width: 820px; margin: 1rem auto 0; padding: 0.75rem 1rem; border: 1px solid hsl(var(--border)); border-radius: 8px; background: hsl(var(--card)); color: hsl(var(--foreground)); font-family: system-ui, -apple-system, sans-serif; }
            .ul-progress[hidden] { display: none !important; }
            .ul-progress-bar { height: 4px; background: hsl(var(--muted)); border-radius: 9999px; overflow: hidden; margin-bottom: 0.6rem; }
            .ul-progress-fill { height: 100%; width: 0%; background: hsl(var(--primary)); border-radius: 9999px; transition: width 0.3s; }
            .ul-progress-row { display: flex; align-items: center; gap: 0.75rem; flex-wrap: wrap; font-size: 0.85rem; color: hsl(var(--muted-foreground)); }
            .ul-progress-where { font-weight: 600; color: hsl(var(--foreground)); }
            .ul-progress-state { padding: 0.1rem 0.5rem; border-radius: 9999px; border: 1px solid hsl(var(--border)); background: hsl(var(--card)); color: hsl(var(--foreground)); }
            .ul-progress-state.logged { border-color: hsl(142 71% 45%); background: hsl(142 40% 18%); color: hsl(142 72% 75%); }
            .ul-progress-state.due { border-color: hsl(38 92% 50%); background: hsl(38 40% 18%); color: hsl(48 96% 75%); }
            .ul-progress-state.mastered { border-color: hsl(var(--brand-text)); background: hsl(217 40% 18%); color: hsl(214 95% 78%); }
            .ul-progress-nav { margin-left: auto; display: flex; gap: 0.5rem; }
            .ul-step { padding: 0.25rem 0.7rem; border: 1px solid hsl(var(--border)); border-radius: 6px; color: hsl(var(--foreground)); text-decoration: none; font-size: 0.8rem; font-weight: 600; background: hsl(var(--card)); }
            .ul-step[hidden] { display: none !important; }
            .ul-step:hover { background: hsl(var(--accent)); text-decoration: none; }
            @media (max-width: 640px) { .ul-progress { margin: 0.5rem 1rem 0 auto; } .ul-progress-nav { margin-left: 0; } }
        }
    }

}