                                            
                                                                                               
public namespace underlayer_content {

using std::string

using std::string_view

public func render_relocation_types() : string {
    var page = HtmlPage()
    render_lesson_nav(&mut page)
    page.defaultPrepare()
    var title = std::string_view("Relocation Types — Underlayer")
    page.appendTitle(&title)

    #html {
        <div class="lesson">
            <div class="a11y-controls">
                <button class="a11y-btn" onclick="toggleHighContrast()" aria-label="Toggle high contrast">HC</button>
                <button class="a11y-btn" onclick="toggleReducedMotion()" aria-label="Toggle reduced motion">RM</button>
                <button class="a11y-btn" onclick="openShortcuts()" aria-label="Keyboard shortcuts">?</button>
            </div>
            <div class="shortcuts-modal" id="shortcuts-modal">
                <div class="shortcuts-backdrop" onclick="closeShortcuts()"></div>
                <div class="shortcuts-dialog">
                    <h3>Keyboard Shortcuts</h3>
                    <dl>
                        <dt><kbd>Ctrl</kbd>+<kbd>K</kbd></dt><dd>Open search</dd>
                        <dt><kbd>Esc</kbd></dt><dd>Close search / dialog</dd>
                        <dt><kbd>↑</kbd></dt><dd>Back to top</dd>
                    </dl>
                    <button onclick="closeShortcuts()" class="shortcuts-close">Close</button>
                </div>
            </div>
            <div class="reading-controls">
                <label>Font: <select id="font-size" onchange="setFontSize(this.value)"><option value="small">Small</option><option value="medium" selected>Medium</option><option value="large">Large</option></select></label>
                <label>Spacing: <select id="line-height" onchange="setLineHeight(this.value)"><option value="compact">Compact</option><option value="normal" selected>Normal</option><option value="relaxed">Relaxed</option></select></label>
                <label>Letters: <select id="letter-spacing" onchange="setLetterSpacing(this.value)"><option value="tight">Tight</option><option value="normal" selected>Normal</option><option value="loose">Loose</option></select></label>
                <label>Width: <select id="content-width" onchange="setContentWidth(this.value)"><option value="narrow">Narrow</option><option value="normal" selected>Normal</option><option value="wide">Wide</option></select></label>
            </div>
            <h1>Relocation Types</h1>

            <div class="unit unit-why">
                <h2>Why This Matters</h2>
                <p>The relocation type determines how the linker computes the value to patch into the binary. Different types produce different addressing modes — absolute addresses, PC-relative offsets, GOT entries, PLT calls. Choosing the wrong type means broken code.</p>
                <p>Understanding relocation types explains why position-independent code (PIC) works differently from non-PIC, and why shared libraries use different call mechanisms than executables.</p>
            </div>

            <div class="unit unit-model">
                <h2>A Simple Model</h2>
                <p>There are two fundamental ways to reference a symbol:</p>
                <ul>
                    <li><strong>Absolute</strong> — "The value IS the symbol's address." Used for data references and non-PIE executables.</li>
                    <li><strong>PC-relative</strong> — "The value is the DISTANCE from here to the symbol." Used for code references and PIE/shared libraries.</li>
                </ul>
                <p>PC-relative is the default for modern code because it's position-independent — the code works at any address without patching.</p>
            </div>

            <div class="unit unit-reality">
                <h2>The Actual Detail</h2>
                <p>The most common x86-64 relocation types:</p>
                <table>
                    <thead>
                        <tr><th scope="col">Type</th><th scope="col">Value</th><th scope="col">Formula</th><th scope="col">Usage</th></tr>
                    </thead>
                    <tbody>
                        <tr><td>R_X86_64_64</td><td>1</td><td>S + A</td><td>Absolute 64-bit address (data references)</td></tr>
                        <tr><td>R_X86_64_PC32</td><td>2</td><td>S + A - P</td><td>32-bit PC-relative (call/jmp in non-PIC)</td></tr>
                        <tr><td>R_X86_64_PLT32</td><td>4</td><td>L + A - P</td><td>32-bit PC-relative via PLT (function calls)</td></tr>
                        <tr><td>R_X86_64_GOTPCRELX</td><td>41</td><td>G + GOT + A - P</td><td>PC-relative to GOT entry (optimized PIC)</td></tr>
                        <tr><td>R_X86_64_32</td><td>10</td><td>S + A (truncated)</td><td>32-bit absolute (non-PIE, low memory)</td></tr>
                    </tbody>
                </table>
                <p>Where:</p>
                <ul>
                    <li><strong>S</strong> = Symbol value (final address)</li>
                    <li><strong>A</strong> = Addend (from r_addend)</li>
                    <li><strong>P</strong> = Place (offset being patched, i.e., r_offset + base address)</li>
                    <li><strong>L</strong> = PLT entry address (for PLT32)</li>
                    <li><strong>G</strong> = GOT entry offset (for GOTPCRELX)</li>
                </ul>
                <p>Key differences between R_X86_64_PC32 and R_X86_64_PLT32:</p>
                <ul>
                    <li><strong>PC32</strong>: Uses the symbol's final address directly. Used for non-PLT references (global variables, non-PIC calls).</li>
                    <li><strong>PLT32</strong>: Uses the PLT entry address. Allows lazy binding — the PLT stub jumps through the GOT, which is resolved at first call.</li>
                </ul>
            </div>

            <div class="unit unit-example">
                <h2>A Real Example</h2>
                <div class="hex-dump">
                    <pre># Non-PIE executable -- uses R_X86_64_PLT32
# test.c: helper() returns 42, caller() calls helper()
$ gcc -no-pie -c test.c
$ readelf -rW test.o
00000000000a  000300000004  R_X86_64_PLT32  0000000000000000  helper - 4

# PIE executable -- uses R_X86_64_GOTPCRELX (optimized PIC)
$ gcc -pie -c test.c
$ readelf -rW test.o
00000000000a  000300000029  R_X86_64_GOTPCRELX  0000000000000000  helper - 8</pre>
                </div>
                <p>The PLT32 relocation generates a direct <code>call</code> instruction. The GOTPCRELX relocation generates a <code>lea + call *reg</code> sequence that goes through the GOT for lazy binding.</p>
            </div>

            <div class="unit unit-interact">
                <h2>Try It</h2>
                <div class="hex-dump"><pre># Compare relocation types: PIE vs non-PIE
# compare.c: calls an external function

# Non-PIE: PLT32
gcc -no-pie -c compare.c
readelf -rW compare.o | grep external

# PIE: GOTPCRELX  
gcc -pie -c compare.c
readelf -rW compare.o | grep external

# See the generated assembly difference
gcc -no-pie -S compare.c -o - | grep call
gcc -pie -S compare.c -o - | grep call</pre></div>
            </div>

            <div class="unit unit-retrieve">
                <h2>Check Your Understanding</h2>
                <p>What does R_X86_64_PLT32 compute?</p>
                <div class="quiz" id="quiz-rt-1">
                    <button class="quiz-option" data-explain="The formula table gives S + A to R_X86_64_64, the absolute data reference. PLT32 is listed separately as L + A - P." onclick="checkQuiz('quiz-rt-1', this, false)">S + A (absolute address)</button>
                    <button class="quiz-option" data-explain="The table lists R_X86_64_PLT32 with formula L + A - P, where L is the PLT entry address and P is the place being patched." onclick="checkQuiz('quiz-rt-1', this, true)">L + A - P (PLT entry address minus current position)</button>
                    <button class="quiz-option" data-explain="That is the table's formula for R_X86_64_GOTPCRELX, which targets a GOT entry. PLT32 uses the PLT entry address L instead." onclick="checkQuiz('quiz-rt-1', this, false)">G + GOT + A - P (GOT entry address)</button>
                    <div class="quiz-feedback"></div>
                </div>
            </div>

            <div class="unit unit-apply">
                <h2>Apply It</h2>
                <p>Why does PIE code use R_X86_64_GOTPCRELX instead of R_X86_64_PLT32?</p>
                <div class="quiz" id="quiz-rt-2">
                    <button class="quiz-option" data-explain="The lesson's answer names relaxation and support for data and code references; it does not claim a raw speed advantage." onclick="checkQuiz('quiz-rt-2', this, false)">GOTPCRELX is faster</button>
                    <button class="quiz-option" data-explain="The lesson's answer: GOTPCRELX lets the linker relax to direct calls when possible and works with both data and code references." onclick="checkQuiz('quiz-rt-2', this, true)">GOTPCRELX allows the linker to optimize to direct calls when possible (relaxation), and works with both data and code references</button>
                    <button class="quiz-option" data-explain="The table describes PLT32 as a 32-bit PC-relative call via the PLT; the difference taught here is relaxation and reference kinds, not address width." onclick="checkQuiz('quiz-rt-2', this, false)">PLT32 doesn't support 64-bit addresses</button>
                    <div class="quiz-feedback"></div>
                </div>
            </div>

            <div class="unit unit-connect">
                <h2>Connect</h2>
                <p>Static relocations are resolved at link time. But shared libraries also need dynamic relocations — patches applied by ld.so at load time. That's the next concept.</p>
            </div>

            <div class="unit unit-retrieve">
                <h2>Sort by Complexity</h2>
                <p>Sort the relocation types from simplest (least work at link time) to most complex (most work):</p>
                <div class="sort-quiz" id="sort-rt-1">
                    <div class="sort-item" draggable="true" data-complexity="1">
                        <span class="sort-text">R_X86_64_64 — absolute 64-bit address (S + A)</span>
                        <span class="sort-handle">⋮⋮</span>
                    </div>
                    <div class="sort-item" draggable="true" data-complexity="3">
                        <span class="sort-text">R_X86_64_GOTPCRELX — GOT entry + linker relaxation</span>
                        <span class="sort-handle">⋮⋮</span>
                    </div>
                    <div class="sort-item" draggable="true" data-complexity="2">
                        <span class="sort-text">R_X86_64_PLT32 — PLT entry (L + A - P)</span>
                        <span class="sort-handle">⋮⋮</span>
                    </div>
                    <div class="sort-item" draggable="true" data-complexity="4">
                        <span class="sort-text">R_X86_64_RELATIVE — base + addend (dynamic relocation)</span>
                        <span class="sort-handle">⋮⋮</span>
                    </div>
                    <button class="sort-check-btn" onclick="checkSort('sort-rt-1')">Check Order</button>
                    <div class="sort-feedback"></div>
                </div>
            </div>
            <div class="unit unit-exercises" id="api-exercises" style="display:none">
                <h2>Practice Exercises</h2>
                <div id="exercise-list"></div>
            </div>
            <div class="swipe-hint">← Swipe to navigate →</div>
            <link rel="prev" href="">
            <link rel="next" href="">
        </div>
        <div class="a11y-toast" id="a11y-toast"></div>

    }

    #css {
        .lesson { max-width: 800px; margin: 0 auto; padding: 2rem; font-family: system-ui, sans-serif; }
        .unit { margin-bottom: 2rem; padding: 1.5rem; border-radius: 8px; border-left: 4px solid; }
        .unit-why { border-color: #3b82f6; background: #eff6ff; }
        .unit-model { border-color: #059669; background: #ecfdf5; }
        .unit-reality { border-color: #d97706; background: #fffbeb; }
        .unit-example { border-color: #8b5cf6; background: #f5f3ff; }
        .unit-interact { border-color: #ec4899; background: #fdf2f8; }
        .unit-retrieve { border-color: #06b6d4; background: #ecfeff; }
        .unit-apply { border-color: #f97316; background: #fff7ed; }
        .unit-connect { border-color: #10b981; background: #ecfdf5; }
        .unit-exercises { border-color: #8b5cf6; background: #f5f3ff; }
        .exercise-card { background: white; border: 1px solid #e5e7eb; border-radius: 8px; padding: 1rem; margin: 0.75rem 0; }
        .exercise-card h4 { margin: 0 0 0.5rem 0; font-size: 0.95rem; }
        .exercise-option { display: block; width: 100%; padding: 0.6rem 0.9rem; margin: 0.4rem 0; border: 1px solid #d1d5db; border-radius: 6px; background: white; cursor: pointer; text-align: left; font-size: 0.92rem; }
        .exercise-option:hover { border-color: #8b5cf6; }
        .exercise-option.correct { border-color: #059669; background: #ecfdf5; }
        .exercise-option.wrong { border-color: #dc2626; background: #fef2f2; }
        .exercise-input { padding: 0.5rem; border: 1px solid #d1d5db; border-radius: 6px; margin-right: 0.5rem; }
        .exercise-feedback { margin-top: 0.6rem; padding: 0.6rem 0.8rem; border-radius: 6px; font-size: 0.9rem; display: none; }
        .exercise-feedback.ok { display: block; background: #ecfdf5; border-left: 3px solid #059669; }
        .exercise-feedback.err { display: block; background: #fef2f2; border-left: 3px solid #dc2626; }
        h1 { font-size: 1.5rem; margin-bottom: 1rem; }
        h2 { font-size: 1.1rem; margin-bottom: 0.75rem; }
        .hex-dump { background: #1e1e1e; color: #d4d4d4; padding: 1rem; border-radius: 6px; font-family: monospace; overflow-x: auto; }
        .quiz { margin-top: 1rem; }
        .quiz-option { display: block; width: 100%; padding: 0.75rem 1rem; margin: 0.5rem 0; border: 1px solid #d1d5db; border-radius: 6px; background: white; cursor: pointer; text-align: left; }
        .quiz-option:hover { border-color: #3b82f6; }
        .quiz-option.correct { border-color: #059669; background: #ecfdf5; }
        .quiz-option.wrong { border-color: #dc2626; background: #fef2f2; }
        .sort-quiz { margin-top: 1rem; }
        .sort-item { display: flex; align-items: center; justify-content: space-between; padding: 0.75rem 1rem; margin-bottom: 0.5rem; border: 1px solid #d1d5db; border-radius: 6px; background: white; cursor: grab; user-select: none; }
        .sort-item:active { cursor: grabbing; background: #f9fafb; }
        .sort-item.dragging { opacity: 0.5; border-style: dashed; }
        .sort-text { flex: 1; font-size: 0.9rem; }
        .sort-handle { color: #9ca3af; font-size: 1.1rem; }
        .sort-item.correct { border-color: #059669; background: #ecfdf5; }
        .sort-item.wrong { border-color: #dc2626; background: #fef2f2; }
        .sort-check-btn { margin-top: 0.75rem; padding: 0.5rem 1rem; border: 1px solid #d1d5db; border-radius: 6px; background: white; cursor: pointer; font-size: 0.9rem; }
        .sort-check-btn:hover { background: #f9fafb; border-color: #3b82f6; }
        .sort-feedback { margin-top: 0.5rem; font-size: 0.9rem; }
        table { width: 100%; border-collapse: collapse; margin: 1rem 0; }
        th, td { padding: 0.5rem; border: 1px solid #d1d5db; text-align: left; }
        th { background: #f9fafb; font-weight: 600; }
        ul, ol { margin: 0.5rem 0; padding-left: 1.5rem; }
        li { margin-bottom: 0.25rem; }
        pre { background: #f3f4f6; padding: 1rem; border-radius: 6px; overflow-x: auto; }
        code { font-family: ui-monospace, monospace; font-size: 0.9em; }
        .reading-controls { display: flex; gap: 1rem; flex-wrap: wrap; margin-bottom: 1.5rem; padding: 0.75rem 1rem; background: #f3f4f6; border-radius: 8px; font-size: 0.85rem; }
        .reading-controls label { display: flex; align-items: center; gap: 0.35rem; }
        .reading-controls select { padding: 0.25rem 0.5rem; border: 1px solid #d1d5db; border-radius: 4px; font-size: 0.85rem; }
        .lesson.font-small { font-size: 0.9rem; }
        .lesson.font-large { font-size: 1.15rem; }
        .lesson.lh-compact p { line-height: 1.4; }
        .lesson.lh-relaxed p { line-height: 2.0; }
        .lesson.ls-tight { letter-spacing: -0.02em; }
        .lesson.ls-loose { letter-spacing: 0.04em; }
        .lesson.w-narrow { max-width: 640px; margin: 0 auto; }
        .lesson.w-wide { max-width: 1100px; margin: 0 auto; }
        .a11y-controls { display: flex; gap: 0.35rem; margin-bottom: 0.5rem; }
        .a11y-btn { width: 2rem; height: 2rem; border: 1px solid #d1d5db; border-radius: 4px; background: white; cursor: pointer; font-size: 0.75rem; font-weight: 600; color: #374151; }
        .a11y-btn:hover { background: #f3f4f6; }
        .a11y-btn.active { background: #1f2937; color: white; border-color: #1f2937; }
        .shortcuts-modal { display: none; position: fixed; inset: 0; z-index: 100; }
        .shortcuts-modal.open { display: flex; align-items: center; justify-content: center; }
        .shortcuts-backdrop { position: absolute; inset: 0; background: rgba(0,0,0,0.5); }
        .shortcuts-dialog { position: relative; background: white; border-radius: 8px; padding: 1.5rem; max-width: 400px; width: 90%; box-shadow: 0 4px 24px rgba(0,0,0,0.15); }
        .shortcuts-dialog h3 { margin: 0 0 1rem; font-size: 1.1rem; }
        .shortcuts-dialog dl { display: grid; grid-template-columns: auto 1fr; gap: 0.5rem 1rem; }
        .shortcuts-dialog dt { font-family: monospace; }
        .shortcuts-dialog dd { margin: 0; color: hsl(var(--muted-foreground)); }
        .shortcuts-close { margin-top: 1rem; padding: 0.4rem 1rem; border: 1px solid #d1d5db; border-radius: 4px; background: white; cursor: pointer; }
        kbd { display: inline-block; padding: 0.15rem 0.4rem; border: 1px solid #d1d5db; border-radius: 3px; background: #f9fafb; font-family: monospace; font-size: 0.85em; }
        .lesson.high-contrast { background: #000; color: #fff; }
        .lesson.high-contrast h1, .lesson.high-contrast h2 { color: #ff0; }
        .lesson.high-contrast a { color: #0ff; }
        .lesson.high-contrast code { background: #222; color: #0f0; }
        .lesson.high-contrast .quiz-option { background: #111; color: #fff; border-color: #555; }
        .lesson.reduced-motion *, .lesson.reduced-motion *::before, .lesson.reduced-motion *::after { animation-duration: 0.01ms !important; transition-duration: 0.01ms !important; }
        @media (min-width: 1440px) { .lesson { max-width: 960px; } }
        @media (orientation: portrait) and (max-width: 768px) {
            .lesson { padding: 1rem; }
            .unit { padding: 1rem; }
            h1 { font-size: 1.3rem; }
            .hex-dump { font-size: 0.8rem; padding: 0.75rem; }
            .quiz-option { padding: 0.6rem 0.75rem; font-size: 0.9rem; }

        
        }

        @media (orientation: landscape) and (max-height: 500px) {
            .lesson { padding: 0.75rem 2rem; }
            .unit { padding: 0.75rem 1rem; margin-bottom: 1rem; }
            h1 { font-size: 1.2rem; margin-bottom: 0.5rem; }
        }
        @media (max-width: 480px) {
            .quiz-option { padding: 0.5rem 0.75rem; font-size: 0.85rem; }
            .tf-quiz { flex-direction: column; }
            .tf-option { width: 100%; }
            .match-row { flex-direction: column; align-items: flex-start; gap: 0.25rem; }
            .match-select { min-width: 100%; }
            .order-item { padding: 0.5rem 0.75rem; }
            .sort-item { padding: 0.5rem 0.75rem; }
        }
        .lesson h1 { font-size: clamp(1.3rem, 3vw, 1.8rem); }
        .lesson h2 { font-size: clamp(1rem, 2.5vw, 1.3rem); }
        .lesson p { font-size: clamp(0.9rem, 2vw, 1.05rem); }
        .lesson code { font-size: clamp(0.8rem, 1.8vw, 0.95em); }
        .feedback-rating { display: flex; align-items: center; gap: 0.5rem; margin-top: 0.75rem; padding: 0.5rem 0.75rem; background: #f9fafb; border-radius: 6px; font-size: 0.85rem; }
        .feedback-rating span { color: hsl(var(--muted-foreground)); }
        .feedback-btn { padding: 0.3rem 0.7rem; border: 1px solid #d1d5db; border-radius: 4px; background: white; cursor: pointer; font-size: 0.85rem; }
        .feedback-btn:hover { background: #f3f4f6; }
        .feedback-btn.selected { background: #1f2937; color: white; border-color: #1f2937; }
        .feedback-thanks { color: #059669; font-size: 0.85rem; display: none; }
        .a11y-toast { position: fixed; bottom: 2rem; left: 50%; transform: translateX(-50%); padding: 0.5rem 1rem; background: #1f2937; color: white; border-radius: 6px; font-size: 0.85rem; z-index: 200; opacity: 0; transition: opacity 0.3s; pointer-events: none; }
        .a11y-toast.show { opacity: 1; }
        .hex-dump, pre { touch-action: manipulation; overflow-x: auto; -webkit-overflow-scrolling: touch; max-width: 100%; }
        table { max-width: 100%; overflow-x: auto; display: block; }
        .tap-feedback { transition: background 0.15s; }
        .tap-feedback:active { background: #e5e7eb !important; }
        .swipe-hint { text-align: center; padding: 0.5rem; color: #9ca3af; font-size: 0.8rem; display: none; }
        @media (pointer: coarse) { .swipe-hint { display: block; } }
        .quiz-option, .tf-option, .recognize-option { -webkit-tap-highlight-color: transparent; }
        .quiz-option:active, .tf-option:active { transform: scale(0.98); transition: transform 0.1s; }
    }
    #js {
        function __ul_ctx() {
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
        function __ul_token() {
            var t = '';
            try { t = localStorage.getItem('session_token') || ''; } catch (e) { t = ''; }
            return t;
        }
        function __ul_report_attempt(correct) {
            var ctx = __ul_ctx();
            if (!ctx) { return; }
            var t = __ul_token();
            var rating = 'again';
            if (correct) { rating = 'good'; }
            var url = '/api/review/submit?concept_id=' + encodeURIComponent(ctx.concept) + '&course_id=' + encodeURIComponent(ctx.course) + '&rating=' + rating;
            // UI-5-01: a cookie-only learner has no localStorage token but still
            // has a valid HttpOnly session.  Never early-return on an empty
            // token -- send credentials so the server resolves the cookie, and
            // add the bearer only for native clients that actually have one.
            var h = { 'Content-Type': 'application/json' };
            if (t) { h['Authorization'] = 'Bearer ' + t; }
            try { fetch(url, { method: 'POST', credentials: 'same-origin', headers: h }).catch(function() {}); } catch (e) {}
        }
        document.addEventListener('click', function(ev) {
            var el = ev.target;
            while (el && el !== document && !(el.classList && el.classList.contains('quiz-option'))) { el = el.parentNode; }
            if (!el || el === document) { return; }
            setTimeout(function() { __ul_report_attempt(el.classList.contains('correct')); }, 80);
        }, true);
        document.addEventListener('change', function(ev) {
            var el = ev.target;
            if (!el || !el.classList) { return; }
            var isBlank = el.classList.contains('fill-blank');
            var isSelect = el.classList.contains('app-select');
            if (!isBlank && !isSelect) { return; }
            var ans = el.getAttribute('data-answer');
            if (!ans) { ans = el.getAttribute('data-correct'); }
            if (!ans) { return; }
            var val = '';
            if (el.value) { val = el.value; }
            val = val.trim();
            __ul_report_attempt(val === ans);
        }, true);
        function checkQuiz(quizId, btn, correct) {
            var quiz = document.getElementById(quizId);
            var options = quiz.querySelectorAll('.quiz-option');
            var feedback = quiz.querySelector('.quiz-feedback');
            for(var i = 0; i < options.length; i++) { options[i].disabled = true; }
            if(correct) {
                btn.classList.add('correct');
                var el = btn.getAttribute('data-explain');
                feedback.textContent = el ? 'Correct. ' + el : 'Correct!';
                feedback.style.color = 'rgb(5,150,105)';
            } else {
                btn.classList.add('wrong');
                var el2 = btn.getAttribute('data-explain');
                feedback.textContent = el2 ? 'Not quite. ' + el2 : 'Not quite. Try again next time.';
                feedback.style.color = 'rgb(220,38,38)';
            }
        }

        function checkSort(quizId) {
            var quiz = document.getElementById(quizId);
            var items = quiz.querySelectorAll('.sort-item');
            var feedback = quiz.querySelector('.sort-feedback');
            var allCorrect = true;
            for(var i = 0; i < items.length; i++) {
                var expected = i + 1;
                var actual = parseInt(items[i].getAttribute('data-complexity'));
                if(actual === expected) {
                    items[i].classList.add('correct');
                    items[i].classList.remove('wrong');
                } else {
                    items[i].classList.add('wrong');
                    items[i].classList.remove('correct');
                    allCorrect = false;
                }
                items[i].draggable = false;
            }
            if(allCorrect) {
                feedback.textContent = 'Correct order!';
                feedback.style.color = 'rgb(5,150,105)';
            } else {
                feedback.textContent = 'Some items are out of order. Review the highlighted items.';
                feedback.style.color = 'rgb(220,38,38)';
            }
        }

        var sortDragSrc = null;
        document.querySelectorAll('.sort-item').forEach(function(item) {
            item.addEventListener('dragstart', function(e) {
                sortDragSrc = this;
                this.classList.add('dragging');
                e.dataTransfer.effectAllowed = 'move';
            });
            item.addEventListener('dragend', function() {
                this.classList.remove('dragging');
            });
            item.addEventListener('dragover', function(e) {
                e.preventDefault();
                e.dataTransfer.dropEffect = 'move';
            });
            item.addEventListener('drop', function(e) {
                e.preventDefault();
                if(sortDragSrc !== this) {
                    var parent = this.parentNode;
                    var srcIdx = Array.prototype.indexOf.call(parent.children, sortDragSrc);
                    var dstIdx = Array.prototype.indexOf.call(parent.children, this);
                    if(srcIdx < dstIdx) {
                        parent.insertBefore(sortDragSrc, this.nextSibling);
                    } else {
                        parent.insertBefore(sortDragSrc, this);
                    }
                }
            });
        });

        (function() {
            var touchStartX = 0;
            var touchStartY = 0;
            var longPressTimer = null;
            document.addEventListener('touchend', function(e) {
                clearTimeout(longPressTimer);
                var dx = e.changedTouches[0].screenX - touchStartX;
                var dy = e.changedTouches[0].screenY - touchStartY;
                if(Math.abs(dx) > 80 && Math.abs(dy) < 40) {
                    if(dx > 0) { var prev = document.querySelector('link[rel="prev"]'); if(prev) window.location.href = prev.href; }
                    else { var next = document.querySelector('link[rel="next"]'); if(next) window.location.href = next.href; }
                }
            }, { passive: true });
            var hexBlocks = document.querySelectorAll('.hex-dump, pre');
            for(var i = 0; i < hexBlocks.length; i++) {
                var el = hexBlocks[i];
                el.style.touchAction = 'pinch-zoom';
            }
        })();
        
        
    

        

    }

    render_exercise_css(&mut page)
    render_exercise_js(&mut page)
    render_exercise_build_js(&mut page)
    return page.toString()
}
}
