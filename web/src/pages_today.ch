// underlayer_web — G2 "Today" page: one click builds the day's plan.
using std::string
using std::string_view
using underlayer_db::DbClient

public namespace underlayer_web {

    public func handle_today_page(db : *DbClient, req : &http::Request) : http::Response {
        var page = HtmlPage()
        page.defaultUniversalSetup()
        page.defaultPrepare()
        page.injectDefaultComponentsTheme()
        underlayer_content::render_theme_boot_js(&mut page, false)
        underlayer_content::render_color_scheme_meta(&mut page)
        var title = std::string_view("Today — Underlayer")
        page.appendTitle(&title)
        render_session_js(&mut page)

        #html {
            {render_nav_bar(&mut page)}
            <main class="container today-page" id="main-content">
                <h1>Today</h1>
                <p class="today-subtitle" id="today-message" aria-live="polite">Your plan for today.</p>
                <div class="today-card">
                    <div class="today-head">
                        <span id="today-goal">A short, finishable session</span>
                        <button class="btn btn-primary" id="today-generate" type="button">Build my day</button>
                    </div>
                    <ol class="today-list" id="today-list" aria-live="polite">
                        <li class="today-empty">Nothing planned yet. Build your day to see what's due.</li>
                    </ol>
                    <p class="today-progress" id="today-progress" aria-live="polite" hidden></p>
                    <div class="today-actions">
                        <button class="btn btn-ghost" id="today-complete" type="button" disabled>Done for today</button>
                        <a class="btn btn-link" href="/review">Go to reviews</a>
                    </div>
                    <p class="today-recap" id="today-recap" aria-live="polite" hidden></p>
                    <p class="today-note">Missed a day? That's fine. Pick up where you are — nothing is lost.</p>
                </div>
            </main>
        }

        #css {
            .today-page { max-width: 46rem; padding: 2rem 1rem; color: hsl(var(--foreground)); }
            .today-page h1 { font-size: 2rem; margin: 0 0 0.5rem; }
            .today-subtitle { color: hsl(var(--muted-foreground)); margin: 0 0 1.5rem; }
            .today-card { border: 1px solid hsl(var(--border)); border-radius: 12px; background: hsl(var(--card)); padding: 1.5rem; }
            .today-head { display: flex; justify-content: space-between; align-items: center; gap: 1rem; flex-wrap: wrap; }
            .today-list { list-style: none; padding: 0; margin: 1.25rem 0; }
            .today-list li { display: flex; justify-content: space-between; gap: 1rem; padding: 0.75rem 0; border-bottom: 1px solid hsl(var(--border)); }
            .today-list .today-empty { color: hsl(var(--muted-foreground)); border-bottom: none; }
            .today-list .today-kind { color: hsl(var(--muted-foreground)); font-size: 0.85rem; }
            .today-list a.today-item-link { color: hsl(var(--primary)); font-weight: 600; text-decoration: none; }
            .today-list a.today-item-link:hover { text-decoration: underline; }
            .today-item-done { flex: 0 0 auto; min-height: 2rem; padding: 0.25rem 0.6rem; border: 1px solid hsl(var(--border)); border-radius: 6px; background: hsl(var(--card)); color: hsl(var(--muted-foreground)); font: inherit; font-size: 0.8rem; cursor: pointer; }
            .today-item-done:hover { border-color: hsl(var(--primary)); color: hsl(var(--primary)); }
            .today-list li.today-item-finished .today-item-link { color: hsl(var(--muted-foreground)); text-decoration: line-through; }
            .today-progress { margin: -0.5rem 0 1rem; font-size: 0.85rem; color: hsl(var(--muted-foreground)); }
            .today-progress[hidden], .today-recap[hidden] { display: none; }
            .today-recap { margin: 1rem 0 0; padding: 0.65rem 0.9rem; border-left: 3px solid hsl(var(--primary)); background: hsl(var(--accent)); color: hsl(var(--foreground)); font-size: 0.9rem; }
            .today-actions { display: flex; gap: 0.75rem; align-items: center; flex-wrap: wrap; }
            .today-note { color: hsl(var(--muted-foreground)); font-size: 0.85rem; margin-top: 1.25rem; }
            .btn { padding: 0.65rem 1.2rem; border-radius: 8px; font-weight: 600; cursor: pointer; border: 1px solid transparent; }
            .btn-primary { background: hsl(var(--primary)); color: hsl(var(--primary-foreground)); }
            .btn-ghost { background: transparent; color: hsl(var(--foreground)); border-color: hsl(var(--border)); }
            .btn-ghost:disabled { opacity: 0.5; cursor: not-allowed; }
            .btn-link { background: transparent; color: hsl(var(--primary)); text-decoration: underline; }
        }

        #js {
            // A built plan has a life beyond this page view. It is kept in
            // localStorage, keyed by day and by the local learner marker, so a
            // reload restores the same items and the same per-item done state
            // (UI-3-06). Nothing sensitive is stored: ids and minute counts
            // already came from the learner's own /api/today/plan response.
            var todayPlan = null;
            function todayHeaders() {
                var h = { 'Content-Type': 'application/json' };
                if (typeof window.__ulHeaders === 'function') {
                    var s = window.__ulHeaders();
                    for (var k in s) { if (Object.prototype.hasOwnProperty.call(s, k)) { h[k] = s[k]; } }
                }
                return h;
            }
            function todayGuest() {
                var id = null;
                try { id = localStorage.getItem('ul_guest_id'); } catch(e) { id = null; }
                return id || '';
            }
            function todayPad(n) { return n < 10 ? '0' + n : String(n); }
            function todayDate() {
                var d = new Date();
                return d.getFullYear() + '-' + todayPad(d.getMonth() + 1) + '-' + todayPad(d.getDate());
            }
            function todayKey() { return 'ul_today_plan_v1_' + (todayGuest() || 'anon'); }
            function todayRead() {
                try {
                    var raw = localStorage.getItem(todayKey());
                    if (!raw) { return null; }
                    var plan = JSON.parse(raw);
                    if (!plan || !Array.isArray(plan.items) || plan.date !== todayDate()) { return null; }
                    return plan;
                } catch (e) { return null; }
            }
            function todaySave() {
                try {
                    if (todayPlan) { localStorage.setItem(todayKey(), JSON.stringify(todayPlan)); }
                    else { localStorage.removeItem(todayKey()); }
                } catch (e) { }
            }
            function todayLabel(item) {
                return item.kind === 'review' ? 'Review ' + item.concept_id : 'Learn ' + item.concept_id;
            }
            function todayPaintProgress() {
                var out = document.getElementById('today-progress');
                if (!out) { return; }
                if (!todayPlan || todayPlan.items.length === 0) { out.hidden = true; return; }
                var doneCount = 0;
                var i = 0;
                while (i < todayPlan.items.length) {
                    if (todayPlan.items[i].done) { doneCount = doneCount + 1; }
                    i = i + 1;
                }
                out.hidden = false;
                out.textContent = doneCount + ' of ' + todayPlan.items.length + ' steps done.';
            }
            function todayPaintRecap() {
                var recap = document.getElementById('today-recap');
                if (!recap) { return; }
                if (!todayPlan || !todayPlan.completed || todayPlan.items.length === 0) {
                    recap.hidden = true; recap.textContent = ''; return;
                }
                var labels = [];
                var i = 0;
                while (i < todayPlan.items.length) { labels.push(todayLabel(todayPlan.items[i])); i = i + 1; }
                recap.textContent = 'Saved for today: ' + labels.join(', ') + '. You can open any of them again.';
                recap.hidden = false;
            }
            function todayRender() {
                var list = document.getElementById('today-list');
                if (!list || !todayPlan) { return; }
                list.textContent = '';
                var courseId = todayPlan.course_id || 'elf';
                var i = 0;
                while (i < todayPlan.items.length) {
                    var item = todayPlan.items[i];
                    var label = todayLabel(item);
                    var li = document.createElement('li');
                    li.className = 'today-item';
                    var left = document.createElement('a');
                    left.className = 'today-item-link';
                    left.textContent = label;
                    left.href = '/courses/' + encodeURIComponent(courseId) + '/lessons/' + encodeURIComponent(item.concept_id);
                    var right = document.createElement('span');
                    right.className = 'today-kind';
                    right.textContent = item.kind === 'review' ? '3 min' : (item.minutes || 6) + ' min';
                    var mark = document.createElement('button');
                    mark.type = 'button';
                    mark.className = 'today-item-done';
                    mark.textContent = item.done ? 'Done' : 'Mark done';
                    mark.disabled = !!item.done;
                    mark.setAttribute('aria-label', 'Mark done: ' + label);
                    (function(entry, btn, row) {
                        btn.addEventListener('click', function() {
                            if (btn.disabled || entry.done) { return; }
                            entry.done = true;
                            btn.disabled = true;
                            btn.textContent = 'Done';
                            row.classList.add('today-item-finished');
                            todayPaintProgress();
                            todaySave();
                        });
                    })(item, mark, li);
                    if (item.done) { li.classList.add('today-item-finished'); }
                    li.appendChild(left);
                    li.appendChild(right);
                    li.appendChild(mark);
                    list.appendChild(li);
                    i = i + 1;
                }
                var done = document.getElementById('today-complete');
                if (done) {
                    done.disabled = todayPlan.completed || todayPlan.items.length === 0;
                    done.textContent = todayPlan.completed ? 'Saved for today' : 'Done for today';
                }
                todayPaintProgress();
                todayPaintRecap();
            }
            function todayLoadStatus() {
                fetch('/api/today?guest_id=' + encodeURIComponent(todayGuest()), { credentials: 'same-origin' })
                    .then(function(r) { return r.json(); })
                    .then(function(d) {
                        var msg = document.getElementById('today-message');
                        if (msg && d.message) { msg.textContent = d.message + '. Your plan for today.'; }
                        if (d.goal_minutes) {
                            var goal = document.getElementById('today-goal');
                            if (goal) { goal.textContent = 'About ' + d.goal_minutes + ' minutes'; }
                        }
                        // Restore before the reader can think the plan was lost.
                        var cached = todayRead();
                        if (cached && (!d.date || cached.date === d.date)) {
                            todayPlan = cached;
                            todayRender();
                        }
                    })
                    .catch(function() {
                        var cached = todayRead();
                        if (cached) { todayPlan = cached; todayRender(); }
                    });
            }
            function todayBuild() {
                fetch('/api/today/plan', {
                    method: 'POST', credentials: 'same-origin', headers: todayHeaders(),
                    body: JSON.stringify({ guest_id: todayGuest() })
                })
                .then(function(r) {
                    if (!r.ok) { throw new Error('http ' + r.status); }
                    return r.json();
                })
                .then(function(d) {
                    if (!Array.isArray(d.items)) { return; }
                    var items = [];
                    var i = 0;
                    while (i < d.items.length) {
                        items.push({ kind: d.items[i].kind || 'lesson',
                                     concept_id: d.items[i].concept_id,
                                     minutes: d.items[i].minutes || 6,
                                     done: false });
                        i = i + 1;
                    }
                    // A rapid double-click replaces the plan rather than
                    // appending a second copy of the same items.
                    todayPlan = { date: todayDate(), plan_id: d.plan_id || '',
                                  course_id: d.course_id || 'elf',
                                  items: items, completed: false };
                    todaySave();
                    todayRender();
                })
                .catch(function() {});
            }
            function todayDone() {
                if (!todayPlan || !todayPlan.plan_id || todayPlan.completed) { return; }
                fetch('/api/today/complete', {
                    method: 'POST', credentials: 'same-origin', headers: todayHeaders(),
                    body: JSON.stringify({ plan_id: todayPlan.plan_id, guest_id: todayGuest() })
                })
                .then(function(r) {
                    if (!r.ok) { throw new Error('http ' + r.status); }
                    return r.json();
                })
                .then(function() {
                    todayPlan.completed = true;
                    todaySave();
                    todayRender();
                })
                .catch(function() {});
            }
            document.addEventListener('DOMContentLoaded', function() {
                var b = document.getElementById('today-generate');
                var d = document.getElementById('today-complete');
                if (b) { b.onclick = todayBuild; }
                if (d) { d.onclick = todayDone; }
                var cached = todayRead();
                if (cached) { todayPlan = cached; todayRender(); }
                todayLoadStatus();
            });
        }
        return underlayer_web::send_page(&page)
    }

}
