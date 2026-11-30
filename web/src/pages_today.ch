// underlayer_web — G2 "Today": the single view of the learner's plan.
//
// UI-5-04: Today used to read only /api/today plus a localStorage day plan,
// while /api/today/plan actually writes a row into the SAME study_plans table
// that /study-plans displays. That made two plan systems with no cross-link.
// Today now reads today's rows from /api/study-plans, renders them, and marks
// sessions complete through PUT /api/study-plans/:id. localStorage is only an
// offline fallback when the API cannot be reached.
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
                        <li class="today-empty">Nothing planned yet. Build your day, or add a session in the Study planner.</li>
                    </ol>
                    <p class="today-progress" id="today-progress" aria-live="polite" hidden></p>
                    <div class="today-actions">
                        <button class="btn btn-ghost" id="today-complete" type="button" disabled>Done for today</button>
                        <a class="btn btn-link" href="/review">Go to reviews</a>
                        <a class="btn btn-link" href="/study-plans">Study planner</a>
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
            .today-list a.today-item-link { color: hsl(var(--brand-text)); font-weight: 600; text-decoration: none; }
            .today-list a.today-item-link:hover { text-decoration: underline; }
            .today-item-done { flex: 0 0 auto; min-height: 2rem; padding: 0.25rem 0.6rem; border: 1px solid hsl(var(--border)); border-radius: 6px; background: hsl(var(--card)); color: hsl(var(--muted-foreground)); font: inherit; font-size: 0.8rem; cursor: pointer; }
            .today-item-done:hover { border-color: hsl(var(--brand-text)); color: hsl(var(--brand-text)); }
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
            .btn-link { background: transparent; color: hsl(var(--brand-text)); text-decoration: underline; }
        }

        #js {
            // The plan comes from /api/study-plans. /api/today/plan writes a row
            // in that same table, so both "Build my day" and the Study planner
            // now land here. localStorage is only an offline fallback.
            var todaySessions = [];
            var todayCompleted = false;
            // UI-7-02: the offline fallback is per LEARNER, not per browser.
            // `ul_guest_id` is one browser-wide value, so without this the
            // second account in the same browser inherited the first account's
            // day ("About 40 minutes", its rows and its Done state) while the
            // server correctly answered [] / "Ready when you are". Resolved from
            // /api/auth/me before any fallback read; 'anon' is the offline case.
            var todayOwner = 'anon';
            // UI-5-06: a stale response from an older build/complete request
            // must never overwrite a newer plan. Every async step captures the
            // generation it started with and applies only if it is still current.
            var todayGeneration = 0;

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
            function todayKey() { return 'ul_today_plan_v1_' + (todayOwner || 'anon'); }
            function todayReadFallback() {
                try {
                    var raw = localStorage.getItem(todayKey());
                    if (!raw) { return null; }
                    var saved = JSON.parse(raw);
                    if (!saved || saved.date !== todayDate() || !Array.isArray(saved.sessions)) { return null; }
                    return saved;
                } catch (e) { return null; }
            }
            function todaySaveFallback() {
                try {
                    var saved = { date: todayDate(), sessions: todaySessions, completed: todayCompleted };
                    localStorage.setItem(todayKey(), JSON.stringify(saved));
                } catch (e) { }
            }
            function todayUseFallback() {
                var saved = todayReadFallback();
                if (!saved) { return false; }
                todaySessions = saved.sessions;
                todayCompleted = !!saved.completed;
                return todaySessions.length > 0;
            }
            function todayLabel(session) {
                return session.kind === 'review' ? 'Review ' + session.concept_id : 'Learn ' + session.concept_id;
            }
            function todayFormatTime(hour) {
                if (hour === null || hour === undefined || isNaN(hour)) { return '--:--'; }
                if (hour === 0) { return '12:00 AM'; }
                if (hour < 12) { return hour + ':00 AM'; }
                if (hour === 12) { return '12:00 PM'; }
                var h = hour - 12;
                return h + ':00 PM';
            }
            function todayFirstConcept(raw) {
                if (!raw || raw.length === 0) { return ''; }
                var comma = raw.indexOf(',');
                if (comma === -1) { return raw; }
                return raw.substring(0, comma);
            }
            // One row from /api/study-plans may carry a JSON array of focus
            // items (Build my day) or plain focus text (Study planner). Both
            // become sessions on this one page.
            function todaySessionsFromPlans(rows) {
                var out = [];
                // UI-6-08: a generated "Build my day" row supersedes ONLY other
                // generated rows. Rows written by the Study planner (plain
                // focus text) are the learner's own sessions and must remain
                // visible after a rebuild -- dropping them made the API and
                // this page disagree. Only the newest generated row is shown,
                // which is what keeps the UI-5-06 reset (0 done) intact.
                var newest = -1;
                var scan = 0;
                while (scan < rows.length) {
                    var probe = rows[scan];
                    if (probe.plan_date === todayDate() &&
                        String(probe.focus_concepts || '').charAt(0) === '[') {
                        var probeTs = probe.created_at || 0;
                        if (probeTs > newest) { newest = probeTs; }
                    }
                    scan = scan + 1;
                }
                var i = 0;
                while (i < rows.length) {
                    var p = rows[i];
                    if (!p.plan_date || p.plan_date !== todayDate()) { i = i + 1; continue; }
                    var focusRaw = String(p.focus_concepts || '');
                    var generated = focusRaw.charAt(0) === '[';
                    if (generated && (p.created_at || 0) !== newest) { i = i + 1; continue; }
                    var done = p.status === 'completed' || p.status === 'skipped';
                    var parsed = null;
                    try { parsed = JSON.parse(p.focus_concepts || ''); } catch (e) { parsed = null; }
                    if (parsed && Array.isArray(parsed) && parsed.length > 0) {
                        var j = 0;
                        while (j < parsed.length) {
                            var it = parsed[j] || {};
                            var cid = it.concept_id || p.course_id || 'concept';
                            out.push({ id: p.id, plan_id: p.id, concept_id: cid,
                                       kind: it.kind || 'lesson', minutes: it.minutes || 3, done: done });
                            j = j + 1;
                        }
                    } else {
                        var raw = p.focus_concepts || '';
                        var cid2 = todayFirstConcept(raw);
                        if (cid2.length === 0 || cid2.charAt(0) === '[') { cid2 = p.course_id || 'elf'; }
                        out.push({ id: p.id, plan_id: p.id, concept_id: cid2,
                                   kind: 'lesson', minutes: p.duration_minutes || 30, done: done });
                    }
                    i = i + 1;
                }
                return out;
            }
            function todayPaintProgress() {
                var out = document.getElementById('today-progress');
                if (!out) { return; }
                if (todaySessions.length === 0) { out.hidden = true; return; }
                var doneCount = 0;
                var i = 0;
                while (i < todaySessions.length) {
                    if (todaySessions[i].done) { doneCount = doneCount + 1; }
                    i = i + 1;
                }
                out.hidden = false;
                out.textContent = doneCount + ' of ' + todaySessions.length + ' steps done.';
            }
            function todayPaintRecap() {
                var recap = document.getElementById('today-recap');
                if (!recap) { return; }
                if (!todayCompleted || todaySessions.length === 0) {
                    recap.hidden = true; recap.textContent = ''; return;
                }
                var labels = [];
                var i = 0;
                while (i < todaySessions.length) { labels.push(todayLabel(todaySessions[i])); i = i + 1; }
                recap.textContent = 'Saved for today: ' + labels.join(', ') + '. You can open any of them again.';
                recap.hidden = false;
            }
            function todayRender() {
                var list = document.getElementById('today-list');
                if (!list) { return; }
                list.textContent = '';
                if (todaySessions.length === 0) {
                    var empty = document.createElement('li');
                    empty.className = 'today-empty';
                    empty.textContent = 'Nothing planned yet. Build your day, or add a session in the Study planner.';
                    list.appendChild(empty);
                }
                var i = 0;
                while (i < todaySessions.length) {
                    var session = todaySessions[i];
                    var label = todayLabel(session);
                    var li = document.createElement('li');
                    li.className = 'today-item';
                    var left = document.createElement('a');
                    left.className = 'today-item-link';
                    left.textContent = label;
                    left.href = '/courses/elf/lessons/' + encodeURIComponent(session.concept_id);
                    var right = document.createElement('span');
                    right.className = 'today-kind';
                    right.textContent = session.kind === 'review' ? '3 min' : (session.minutes || 6) + ' min';
                    var mark = document.createElement('button');
                    mark.type = 'button';
                    mark.className = 'today-item-done';
                    mark.textContent = session.done ? 'Done' : 'Mark done';
                    mark.disabled = !!session.done;
                    mark.setAttribute('aria-label', 'Mark done: ' + label);
                    (function(entry, btn, row) {
                        btn.addEventListener('click', function() {
                            if (btn.disabled || entry.done) { return; }
                            var gen = todayGeneration;
                            btn.disabled = true;
                            fetch('/api/study-plans/' + encodeURIComponent(entry.id), {
                                method: 'PUT', credentials: 'same-origin', headers: todayHeaders(),
                                body: JSON.stringify({ status: 'completed' })
                            }).then(function(r) {
                                if (!r.ok) { throw new Error('http ' + r.status); }
                                return r.json();
                            }).then(function() {
                                if (gen !== todayGeneration) { return; }
                                entry.done = true;
                                todaySaveFallback();
                                todayRender();
                            }).catch(function() { btn.disabled = false; });
                        });
                    })(session, mark, li);
                    if (session.done) { li.classList.add('today-item-finished'); }
                    li.appendChild(left);
                    li.appendChild(right);
                    li.appendChild(mark);
                    list.appendChild(li);
                    i = i + 1;
                }
                var allDone = todaySessions.length > 0;
                var di = 0;
                while (di < todaySessions.length) {
                    if (!todaySessions[di].done) { allDone = false; }
                    di = di + 1;
                }
                todayCompleted = allDone;
                var done = document.getElementById('today-complete');
                if (done) {
                    done.disabled = todayCompleted || todaySessions.length === 0;
                    done.textContent = todayCompleted ? 'Saved for today' : 'Done for today';
                }
                // UI-6-08: the estimate must match the items actually shown,
                // not a fixed goal from /api/today (which said "About 15
                // minutes" beside a 25-minute planner session).
                var goal = document.getElementById('today-goal');
                if (goal) {
                    var totalMinutes = 0;
                    var mi = 0;
                    while (mi < todaySessions.length) {
                        totalMinutes = totalMinutes + (todaySessions[mi].minutes || 0);
                        mi = mi + 1;
                    }
                    goal.textContent = totalMinutes === 1 ? 'About 1 minute' : 'About ' + totalMinutes + ' minutes';
                }
                todayPaintProgress();
                todayPaintRecap();
            }
            function todayLoadPlans(gen) {
                fetch('/api/study-plans', { credentials: 'same-origin' })
                    .then(function(r) {
                        if (!r.ok) { throw new Error('http ' + r.status); }
                        return r.json();
                    })
                    .then(function(rows) {
                        if (gen !== todayGeneration) { return; }
                        if (!Array.isArray(rows)) { todayUseFallback(); todayRender(); return; }
                        todaySessions = todaySessionsFromPlans(rows);
                        if (todaySessions.length === 0) { todayUseFallback(); }
                        else { todaySaveFallback(); }
                        todayRender();
                    })
                    .catch(function() {
                        if (gen !== todayGeneration) { return; }
                        todayUseFallback();
                        todayRender();
                    });
            }
            function todayLoadStatus() {
                var gen = todayGeneration;
                fetch('/api/today?guest_id=' + encodeURIComponent(todayGuest()), { credentials: 'same-origin' })
                    .then(function(r) { return r.json(); })
                    .then(function(d) {
                        if (gen !== todayGeneration) { return; }
                        // UI-5-15: the API message is a complete sentence. The
                        // old unconditional '. Your plan for today.' produced
                        // "Today's plan is ready. Your plan for today.".
                        var msg = document.getElementById('today-message');
                        if (msg && d.message) { msg.textContent = d.message; }
                        // UI-6-08: the estimate is derived from the displayed
                        // rows in todayRender(), never from d.goal_minutes.
                    })
                    .catch(function() { });
                todayLoadPlans(gen);
            }
            function todayBuild() {
                // A new plan is a new generation: any in-flight completion or
                // status response from the previous plan is discarded.
                todayGeneration = todayGeneration + 1;
                var gen = todayGeneration;
                fetch('/api/today/plan', {
                    method: 'POST', credentials: 'same-origin', headers: todayHeaders(),
                    body: JSON.stringify({ guest_id: todayGuest() })
                })
                .then(function(r) {
                    if (!r.ok) { throw new Error('http ' + r.status); }
                    return r.json();
                })
                .then(function() {
                    if (gen !== todayGeneration) { return; }
                    // UI-5-06: start the replacement at 0 done with an enabled
                    // completion control and no stale recap. All three come
                    // from todayRender(), which derives them from the fresh
                    // rows fetched below; nothing is inherited from the old
                    // plan.
                    todaySessions = [];
                    todayCompleted = false;
                    todayRender();
                    todayLoadPlans(gen);
                })
                .catch(function() { });
            }
            function todayDone() {
                if (todaySessions.length === 0 || todayCompleted) { return; }
                var gen = todayGeneration;
                var chain = Promise.resolve(true);
                var i = 0;
                while (i < todaySessions.length) {
                    var entry = todaySessions[i];
                    if (!entry.done) {
                        (function(item) {
                            chain = chain.then(function() {
                                return fetch('/api/study-plans/' + encodeURIComponent(item.id), {
                                    method: 'PUT', credentials: 'same-origin', headers: todayHeaders(),
                                    body: JSON.stringify({ status: 'completed' })
                                }).then(function(r) { return r.ok; }).catch(function() { return false; });
                            });
                        })(entry);
                    }
                    i = i + 1;
                }
                chain.then(function() {
                    if (gen !== todayGeneration) { return; }
                    var first = todaySessions[0];
                    if (first && first.plan_id) {
                        fetch('/api/today/complete', {
                            method: 'POST', credentials: 'same-origin', headers: todayHeaders(),
                            body: JSON.stringify({ plan_id: first.plan_id })
                        }).catch(function() { });
                    }
                    var j = 0;
                    while (j < todaySessions.length) { todaySessions[j].done = true; j = j + 1; }
                    todayCompleted = true;
                    todaySaveFallback();
                    todayRender();
                });
            }
            // Resolve the owner BEFORE reading the fallback. Rendering the
            // anonymous key first would flash account A's rows to account B --
            // the exact leak this fixes. An unreachable server degrades to the
            // anonymous key, which is the honest offline answer.
            function todayStartAs(owner) {
                todayOwner = owner || 'anon';
                todayUseFallback();
                todayRender();
                todayLoadStatus();
            }
            document.addEventListener('DOMContentLoaded', function() {
                var b = document.getElementById('today-generate');
                var d = document.getElementById('today-complete');
                if (b) { b.onclick = todayBuild; }
                if (d) { d.onclick = todayDone; }
                fetch('/api/auth/me', { credentials: 'same-origin' })
                    .then(function(r) { if (!r.ok) { throw new Error('http ' + r.status); } return r.json(); })
                    .then(function(me) { todayStartAs(me && me.learner_id ? me.learner_id : 'anon'); })
                    .catch(function() { todayStartAs('anon'); });
            });
        }
        return underlayer_web::send_page(&page)
    }

}
