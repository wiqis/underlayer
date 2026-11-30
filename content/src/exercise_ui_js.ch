// Shared exercise loader + builders for all 8 lesson types (4.1.29).
// Self-contained: own context parser, injects #api-exercises when missing.
// Wired from render_lesson_js and from every ELF lesson page.
public namespace underlayer_content {

    public func render_exercise_js(page : &mut HtmlPage) {
        #js {
            function __ul_ex_ctx() {
                var parts = window.location.pathname.split('/').filter(function(p) { return p.length > 0; });
                if (parts.length >= 4) {
                    if (parts[0] === 'courses') {
                        if (parts[2] === 'lessons') {
                            return { course: parts[1], concept: parts[3] };
                        }
                    }
                }
                return null;
            }
            function __ul_ex_ensure() {
                var box = document.getElementById('api-exercises');
                if (!box) {
                    box = document.createElement('div');
                    box.id = 'api-exercises';
                    box.className = 'unit unit-exercises';
                    box.style.display = 'none';
                    var h = document.createElement('h2');
                    h.textContent = 'Practice Exercises';
                    box.appendChild(h);
                    var list = document.createElement('div');
                    list.id = 'exercise-list';
                    box.appendChild(list);
                    var lesson = document.querySelector('.lesson');
                    if (lesson) { lesson.appendChild(box); } else { document.body.appendChild(box); }
                }
                var list = document.getElementById('exercise-list');
                if (!list) {
                    list = document.createElement('div');
                    list.id = 'exercise-list';
                    box.appendChild(list);
                }
                return list;
            }
            function __ul_ex_submit(ex, answer, controls, fb) {
                var i = 0;
                while (i < controls.length) { controls[i].disabled = true; i = i + 1; }
                var url = '/api/exercises/submit?exercise_id=' + encodeURIComponent(ex.id) +
                    '&answer=' + encodeURIComponent(answer) +
                    '&course_id=' + encodeURIComponent(__ul_ex_ctx() ? __ul_ex_ctx().course : '');
                // UI-5-01: the learning loop writes exercise results to the
                // resolved learner. A cookie-only session has no localStorage
                // token, so send the cookie and add a Bearer only for clients
                // that actually carry one (never an empty/malformed header).
                var eh = { 'Content-Type': 'application/json' };
                if (typeof window.__ulToken === 'function') {
                    var et = window.__ulToken();
                    if (et) { eh['Authorization'] = 'Bearer ' + et; }
                }
                fetch(url, { method: 'POST', credentials: 'same-origin', headers: eh })
                    .then(function(r) { return r.json(); })
                    .then(function(res) {
                        if (res.correct) {
                            fb.className = 'exercise-feedback ok';
                        } else {
                            fb.className = 'exercise-feedback err';
                        }
                        // I3: both outcomes explain the answer from the lesson.
                        // Calm framing, no judgement or score. The server's
                        // why_wrong names the chosen option and gives the
                        // lesson-sourced reason; explanation is always the
                        // verified answer key. Older servers lack why_wrong,
                        // so the fallback keeps the shipped shape working.
                        var text = '';
                        if (res.correct) {
                            text = res.explanation ? res.explanation : 'That matches the lesson.';
                        } else {
                            text = res.why_wrong ? res.why_wrong : (res.explanation || 'Look at the lesson again.');
                            if (res.correct_answer) {
                                text = text + ' The lesson gives ' + res.correct_answer + '.';
                            }
                        }
                        fb.textContent = text;
                        // 4.2.19: the real streak is shown only when the server
                        // resolved a learner. A signed-out answer returns 0,
                        // and printing "0 in a row" would be a misleading
                        // verdict on progress that does not exist.
                        if (res.authenticated === true && res.streak > 0) {
                            var st = document.createElement('span');
                            st.className = 'exercise-streak';
                            st.textContent = ' - ' + res.streak + ' correct in a row';
                            fb.appendChild(st);
                        }
                        if (typeof __ul_report_attempt === 'function') { __ul_report_attempt(res.correct); }
                        // G4: three consecutive misses offer a break, never a
                        // red verdict or a percentage score.
                        if (typeof window.__ulPacingReportResult === 'function') { window.__ulPacingReportResult(res.correct === true); }
                    })
                    .catch(function() {
                        // G6: the quiz can still be completed offline. Record
                        // the attempt locally; replay goes through the same
                        // unit-progress queue, never through a review rating.
                        var ctx = __ul_ex_ctx();
                        if (ctx && typeof window.__ulQueueUnit === 'function') {
                            window.__ulQueueUnit(ctx.course, ctx.concept, 'unit-exercises', 1, 'seen');
                        }
                        fb.className = 'exercise-feedback';
                        fb.textContent = 'Saved on this device. It will sync when you are back online.';
                    });
            }
            // 4.1.30: progressive hints, wired to the repaired I2 route.
            // GET /api/exercises/hint takes exercise_id + a 1..3 level. Each
            // click asks for the next level; the server never invents a deeper
            // hint from the explanation, it falls back to its own authored text.
            // The endpoint is public but the fetch carries the cookie and the
            // legacy bearer exactly like the submit call, so behaviour matches
            // a signed-in session without leaking anything.
            function __ul_ex_add_hint(card, ex) {
                if (!card || !ex || !ex.id) { return; }
                var box = document.createElement('div');
                box.className = 'exercise-hint-box';
                var btn = document.createElement('button');
                btn.type = 'button';
                btn.className = 'exercise-check';
                // G4 retry ladder: conceptual -> directional -> reveal, with an
                // explicit "continue anyway" on the last rung. No verdict words.
                btn.textContent = 'Conceptual hint';
                var out = document.createElement('p');
                out.className = 'exercise-hint';
                out.setAttribute('aria-live', 'polite');
                var level = 0;
                // The endpoint reports how many rungs are actually authored.
                // Only hint1 is seeded for the ELF bank, so pretending there
                // are three distinct hints was a false ladder: all three
                // clicks showed the same sentence and the last one never
                // revealed the answer. Start conservative; the first response
                // corrects the label.
                var maxLevel = 3;
                var answerText = ex.answer || 'see the lesson';
                var labels = ['Conceptual hint', 'Directional hint', 'Reveal and continue'];
                btn.onclick = function() {
                    if (level >= maxLevel) { return; }
                    level = level + 1;
                    var url = '/api/exercises/hint?exercise_id=' + encodeURIComponent(ex.id) + '&level=' + level;
                    var h = {};
                    if (typeof window.__ulHeaders === 'function') { h = window.__ulHeaders(); }
                    fetch(url, { credentials: 'same-origin', headers: h })
                        .then(function(r) { return r.json(); })
                        .then(function(d) {
                            if (d.max_level && d.max_level >= 1 && d.max_level <= 3) {
                                maxLevel = d.max_level;
                            }
                            if (d.answer) { answerText = d.answer; }
                            var text = d.hint ? d.hint : 'No hint is authored for this item yet.';
                            out.textContent = text;
                            if (level >= maxLevel) {
                                btn.disabled = true;
                                btn.textContent = maxLevel === 1 ? 'Hint shown' : 'Revealed';
                                var reveal = document.createElement('button');
                                reveal.type = 'button';
                                reveal.className = 'exercise-check';
                                reveal.textContent = 'Reveal the answer';
                                reveal.onclick = function() {
                                    out.textContent = 'Answer: ' + answerText;
                                    reveal.disabled = true;
                                };
                                box.appendChild(reveal);
                                var cont = document.createElement('button');
                                cont.type = 'button';
                                cont.className = 'exercise-check';
                                cont.textContent = 'Continue anyway';
                                cont.onclick = function() {
                                    out.textContent = 'Answer: ' + answerText;
                                    reveal.disabled = true;
                                    cont.disabled = true;
                                };
                                box.appendChild(cont);
                            } else {
                                btn.textContent = labels[level];
                            }
                        })
                        .catch(function() { out.textContent = 'Hint not available right now.'; });
                };
                box.appendChild(btn);
                box.appendChild(out);
                card.appendChild(box);
            }

            function __ul_ex_load() {
                var ctx = __ul_ex_ctx();
                if (!ctx) { return; }
                var list = __ul_ex_ensure();
                var box = document.getElementById('api-exercises');
                fetch('/api/exercises/' + encodeURIComponent(ctx.concept), { credentials: 'same-origin' })
                    .then(function(r) { return r.json(); })
                    .then(function(data) {
                        if (!data.exercises || data.exercises.length === 0) { return; }
                        box.style.display = '';
                        var i = 0;
                        while (i < data.exercises.length) {
                            var card = __ul_ex_build(data.exercises[i]);
                            list.appendChild(card);
                            __ul_ex_add_hint(card, data.exercises[i]);
                            i = i + 1;
                        }
                    })
                    .catch(function() {});
            }
            document.addEventListener('DOMContentLoaded', function() { __ul_ex_load(); });
        }
    }

}
