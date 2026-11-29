// underlayer_content - journey actions: takeaway, gate, recall, pacing, finish.
//
// Every decision here is reversible and local.  There is no score, no streak and
// no verdict: "I'm stuck - show me" always reveals an answer and always lets the
// learner continue.  The only persisted data is a short written takeaway and the
// exact step, both in localStorage under (course, concept, step).
using std::string
using std::string_view

public namespace underlayer_content {

    public func render_journey_actions_js(page : &mut HtmlPage) {
        #js {
            // Lessons author their own checkQuiz, which disables every option
            // on the first click. This is the one journey-level replacement:
            // it runs after the lesson script, keeps the options enabled and
            // always highlights the right answer beside the explanation, so a
            // wrong first guess is something a learner can correct in place.
            function checkQuiz(quizId, btn, correctArg) {
                var quiz = document.getElementById(quizId);
                if(!quiz || !btn) { return; }
                var options = quiz.querySelectorAll('.quiz-option');
                var feedback = quiz.querySelector('.quiz-feedback');
                var right = null;
                var i = 0;
                while(i < options.length) {
                    var o = options[i];
                    o.disabled = false;
                    o.classList.remove('wrong', 'correct');
                    var attr = o.getAttribute('onclick') || '';
                    if(attr.indexOf('true)') >= 0) { right = o; }
                    i = i + 1;
                }
                var correct = correctArg === true || btn.getAttribute('data-correct') === 'true';
                var explain = btn.getAttribute('data-explain') || '';
                // A corrected answer must not inherit the earlier "Good try"
                // note: clear the journey-level box on every answer, then let
                // the delegated handler add a new note only for a wrong guess.
                jqActionFeedback('');
                if(correct) {
                    if(right) { right.classList.add('correct'); }
                    if(feedback) {
                        feedback.className = 'quiz-feedback jq-correct';
                        feedback.textContent = 'Correct. ' + explain;
                        feedback.style.color = 'hsl(142 71% 45%)';
                    }
                } else {
                    btn.classList.add('wrong');
                    if(right && right !== btn) { right.classList.add('correct'); }
                    if(feedback) {
                        feedback.className = 'quiz-feedback jq-wrong';
                        feedback.textContent = 'Not quite. ' + explain + ' The correct option is highlighted - try it again.';
                        feedback.style.color = 'hsl(var(--foreground))';
                    }
                }
            }

            function jqIsSpace(ch) {
                return ch === ' ' || ch === String.fromCharCode(9) || ch === String.fromCharCode(10) || ch === String.fromCharCode(13);
            }

            function jqWordCount(s) {
                var t = jqTrim(s);
                var n = 0;
                var inWord = false;
                var i = 0;
                while(i < t.length) {
                    if(jqIsSpace(t.charAt(i))) { inWord = false; }
                    else if(!inWord) { n = n + 1; inWord = true; }
                    i = i + 1;
                }
                return n;
            }

            function jqClampWords(s) {
                var t = jqTrim(s);
                var words = [];
                var cur = '';
                var i = 0;
                while(i < t.length) {
                    var ch = t.charAt(i);
                    if(jqIsSpace(ch)) {
                        if(cur.length > 0) { words.push(cur); cur = ''; }
                    } else { cur = cur + ch; }
                    i = i + 1;
                }
                if(cur.length > 0) { words.push(cur); }
                var out = '';
                var k = 0;
                while(k < words.length && k < 25) {
                    if(k > 0) { out = out + ' '; }
                    out = out + words[k];
                    k = k + 1;
                }
                return out;
            }

            function jqNote() {
                var el = jqEl('ul-journey-note');
                return el ? el.value : '';
            }

            function jqPrepareNote(i) {
                var el = jqEl('ul-journey-note');
                if(!el) { return; }
                el.value = jqGet(jqKey('note:' + i));
                var w = jqEl('ul-journey-words');
                if(w) { w.textContent = jqWordCount(el.value) + ' / 25 words'; }
            }

            function jqOnNote() {
                var el = jqEl('ul-journey-note');
                if(!el) { return; }
                var clamped = jqClampWords(el.value);
                if(el.value !== clamped) { el.value = clamped; }
                jqSet(jqKey('note:' + jqState.idx), el.value);
                var w = jqEl('ul-journey-words');
                if(w) { w.textContent = jqWordCount(el.value) + ' / 25 words'; }
                jqUpdateContinue();
            }

            function jqHasAction(u) {
                if(u.querySelector('.quiz-option')) { return true; }
                if(u.querySelector('.fill-blank')) { return true; }
                if(u.querySelector('.hex-byte')) { return true; }
                if(u.querySelector('.exercise-option')) { return true; }
                if(u.querySelector('.tf-option')) { return true; }
                if(u.querySelector('.recognize-option')) { return true; }
                return false;
            }

            function jqPrepareGate(i) {
                var u = jqState.units[i];
                var done = jqGet(jqKey('done:' + i)) === '1';
                jqState.gate[i] = done;
                var reveal = jqEl('ul-journey-reveal');
                if(reveal) { reveal.textContent = "I'm stuck - show me"; }
            }

            function jqActionFeedback(text) {
                var box = jqEl('ul-journey-feedback');
                if(!box) { return; }
                // Clear the TEXT as well as the visibility. A hidden box that
                // still says "Good try..." is a stale verdict a screen reader
                // can still reach, and it reappears if the box is shown again.
                if(text && jqTrim(text).length > 0) { box.textContent = text; jqHide(box, false); }
                else { box.textContent = ''; jqHide(box, true); }
            }

            function jqMarkAction() {
                var i = jqState.idx;
                jqState.gate[i] = true;
                jqSet(jqKey('done:' + i), '1');
                jqUpdateContinue();
            }

            function jqUpdateContinue() {
                var btn = jqEl('ul-journey-continue');
                if(!btn) { return; }
                var i = jqState.idx;
                var u = jqState.units[i];
                var ok = jqState.gate[i] === true;
                // An action unit is unlocked by its action only. The written
                // note is the fallback action for steps that have no widget.
                if(!u || !jqHasAction(u)) { ok = ok || jqWordCount(jqNote()) > 0; }
                btn.disabled = !ok;
            }

            // Retrieval is a gate, not a test of the last quiz the learner
            // happened to meet. Searching backwards for the nearest
            // unit-retrieve asked the SAME old question for every step after
            // it. Ask about the step just finished, and from step three on add
            // one question from an earlier step. Both reveals are escape
            // hatches: either one marks the step done.
            function jqRecallQA(point, u) {
                // A step can honestly have no new fact. Quoting the mandated
                // "No new fact to memorise" line back as a recall prompt tells
                // the learner nothing to retrieve; ask about the step itself.
                if((point.length === 0 || point.indexOf('No new fact to memorise') === 0) && u) {
                    var stored = jqTrim(u.getAttribute('data-recall-a') || '');
                    var title = jqTitle(u);
                    var fallback = stored.length > 0 ? stored : title;
                    if(fallback.length > 0) {
                        return { q: 'Recall the idea from ' + title + '. In your own words, what did it mean?', a: fallback };
                    }
                }
                if(point.length === 0 && u) { point = jqKeyPoint(u); }
                var ask = 'You saw: ' + point + '. In your own words, what did it mean?';
                if(point.length > 0 && point.charAt(point.length - 1) === '.') {
                    ask = 'You saw: ' + point + ' In your own words, what did it mean?';
                }
                return { q: ask, a: point };
            }

            function jqPrepareRetrieval(i) {
                var box = jqEl('ul-journey-retrieve');
                var ask2 = jqEl('ul-journey-ask-earlier');
                var reveal2 = jqEl('ul-journey-reveal-earlier');
                var answer2 = jqEl('ul-journey-answer-earlier');
                if(!box) { return; }
                var recall = jqEl('ul-journey-recall');
                var recall2 = jqEl('ul-journey-recall-earlier');
                var label2 = jqEl('ul-journey-recall-label-earlier');
                var submit2 = jqEl('ul-journey-recall-submit-earlier');
                if(recall) { recall.value = ''; }
                if(recall2) { recall2.value = ''; }
                if(i === 0) {
                    jqHide(box, true);
                    jqHide(ask2, true);
                    jqHide(reveal2, true);
                    jqHide(answer2, true);
                    jqHide(label2, true);
                    jqHide(recall2, true);
                    jqHide(submit2, true);
                    return;
                }
                var prev = jqState.units[i - 1];
                var point = jqTrim(prev.getAttribute('data-remember') || '');
                var qa = jqRecallQA(point, prev);
                var ask = jqEl('ul-journey-ask');
                var answer = jqEl('ul-journey-answer');
                var reveal = jqEl('ul-journey-reveal');
                if(ask) { ask.textContent = qa.q; }
                if(answer) { answer.textContent = qa.a; jqHide(answer, true); }
                if(reveal) { reveal.textContent = "I'm stuck - show me"; }
                if(i >= 2) {
                    var earlier = jqState.units[i - 2];
                    var earlierPoint = jqTrim(earlier.getAttribute('data-remember') || '');
                    var qa2 = jqRecallQA(earlierPoint, earlier);
                    if(ask2) { ask2.textContent = 'From earlier: ' + qa2.q; jqHide(ask2, false); }
                    if(answer2) { answer2.textContent = qa2.a; jqHide(answer2, true); }
                    if(reveal2) { reveal2.textContent = "I'm stuck - show me"; jqHide(reveal2, false); }
                    jqHide(label2, false);
                    jqHide(recall2, false);
                    jqHide(submit2, false);
                } else {
                    jqHide(ask2, true);
                    jqHide(reveal2, true);
                    jqHide(answer2, true);
                    jqHide(label2, true);
                    jqHide(recall2, true);
                    jqHide(submit2, true);
                }
                jqHide(box, false);
            }

            // Writing an answer is a valid way through a recall gate. No score,
            // no marking: the answer stays private to this device and the
            // learner chooses the reveal whenever they want it.
            function jqRecallAnswered(earlier) {
                var input = jqEl(earlier ? 'ul-journey-recall-earlier' : 'ul-journey-recall');
                if(!input) { return; }
                var text = jqTrim(input.value);
                if(text.length === 0) {
                    // Quote the control's CURRENT label instead of a stale
                    // spelling of it; a learner should never be told to press
                    // a button that is not on screen (UI-3-14).
                    var revealButton = jqEl('ul-journey-reveal');
                    var revealLabel = revealButton ? jqTrim(revealButton.textContent) : '';
                    if (earlier) {
                        revealButton = jqEl('ul-journey-reveal-earlier');
                        revealLabel = revealButton ? jqTrim(revealButton.textContent) : '';
                    }
                    if (revealLabel.length === 0) { revealLabel = 'show me'; }
                    jqActionFeedback('Write a few words, or use "' + revealLabel + '" to see the answer.');
                    return;
                }
                jqActionFeedback('Noted. Carry that idea into the next step.');
                jqMarkAction();
            }

            function jqReveal() {
                var answer = jqEl('ul-journey-answer');
                if(answer) { jqHide(answer, false); }
                var reveal = jqEl('ul-journey-reveal');
                if(reveal) { reveal.textContent = 'Answer shown - continue when ready'; }
                jqMarkAction();
            }

            function jqRevealEarlier() {
                var answer = jqEl('ul-journey-answer-earlier');
                if(answer) { jqHide(answer, false); }
                var reveal = jqEl('ul-journey-reveal-earlier');
                if(reveal) { reveal.textContent = 'Answer shown - continue when ready'; }
                jqMarkAction();
            }

        }
    }
}

