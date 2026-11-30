// underlayer_web — Dashboard: what am I doing (7.2.4, 7.2.5, 1.5.20).
//
// WHAT THIS PAGE ALREADY SHOWED, measured on 2026-10-02, because the
// instruction was to read it before building anything:
//
//   * Four stat cards (total / mastered / learning / reviewing), a Knowledge
//     Health card with three bars, a Review Queue card with two badges and a
//     Start Review button.
//
// AND WHAT EVERY ONE OF THOSE NUMBERS WAS: `course_id` was the literal "elf",
// hardcoded on line 14, on a platform with 34 courses.  So "Total Concepts 24"
// was true only for someone studying ELF, and for a learner deep into the RISC-V
// assembly course -- a course with a different number of concepts entirely --
// the dashboard reported ELF's numbers and said so with a straight face.  It is
// now driven by the same ?course_id= the rest of the progress API reads, and
// the manifest supplies the total instead of a constant.
//
// WHAT IT DID NOT SHOW, which is the whole of the request: nothing about WHICH
// COURSES the learner is in (the `enrollments` table existed with a full CRUD
// layer and zero rows, because nothing wrote to it), and nothing about WHICH
// QUIZES they got wrong (the per-attempt record did not exist -- see
// repository/src/exercise_attempts.ch for why no view could have shown it).
//
// SO THIS PAGE GAINS TWO LISTS, not a new page.  A parallel dashboard would
// have been the same six questions in a second place with its own stale copy
// of the answers; the two lists answer the two questions that had none.
using std::string
using std::string_view
using std::vector
using underlayer_db::DbClient

public namespace underlayer_web {

    public func handle_dashboard(db : *DbClient, courses_dir : &string, req : &http::Request) : http::Response {
        // THE SIGN-IN GATE, BEFORE ANY QUERY.
        //
        // This used to resolve a learner and fall back to the shared "demo"
        // identity, then build the whole page anyway -- which is how a
        // signed-out visitor got a dashboard of ~38 zeroes that are not theirs
        // and cannot become theirs.  The fallback is DELETED here rather than
        // papered over downstream: there is no shared bucket worth protecting
        // on a page whose entire content is "your numbers", because with no
        // account there are no numbers.
        //
        // Returning EARLY also means a gated page issues no learner queries at
        // all, so there is nothing to leak and nothing to cache wrongly.
        // See pages_auth_gate.ch for the full argument, and for which pages are
        // deliberately NOT gated (the ones a stranger has to be able to read).
        if(!has_session(db, req)) {
            // Redirect, not an in-place card: see pages_auth_gate.ch for why this

            // changed, and for why it cannot loop.

            var gate_path = string("/dashboard")
            return redirect_to_login(&gate_path)
        }
        var learner_id = auth_get_learner_id(db, req)
        var signed_in = learner_id.size() > 0
        var course_id = progress_course_id(req)

        var states = underlayer_repository::get_all_concept_states(db, &learner_id, &course_id)
        var health = underlayer_learning::compute_knowledge_health(&states)
        var depth = underlayer_learning::compute_depth_score(&states)
        var total_concepts = manifest_concept_total(courses_dir, &course_id)
        if(total_concepts == 0) { total_concepts = health.total_concepts }
        var breadth = underlayer_learning::compute_breadth_score(&states, total_concepts)
        // The Progress component takes an int percentage; the scores are doubles.
        var depth_as_int = depth as int
        var breadth_as_int = breadth as int
        var cov = underlayer_learning::compute_course_coverage(&course_id, &states, total_concepts)
        // A fresh account has no read concepts: showing 0.000% three times is a
        // verdict on a learner who has not started, not information. Hide the
        // derived bars until there is at least one read concept.
        var score_class = string("journey-health-scores")
        if(cov.concepts_started == 0) { score_class.append_view(string_view(" score-empty")) }

        var due_items = underlayer_repository::get_due_review_items(db, &learner_id, &course_id, 1000)
        var new_count = 0
        // UI-5-05: "New" counts rows never reviewed; "Due" is the shared
        // FSRS-filtered definition. The two are intentionally different and
        // now carry different labels, but "Due" agrees everywhere.
        var due_count = count_due_reviews(db, &learner_id, &course_id)
        var i : size_t = 0
        while(i < due_items.size()) {
            var item = due_items.at_ref(i)
            if(item.last_review == 0) { new_count = new_count + 1 }
            i = i + 1
        }

        var page = HtmlPage()
        page.defaultUniversalSetup()
        page.defaultPrepare()
        page.injectDefaultComponentsTheme()
        page.appendTitle(std::string_view("Dashboard — Underlayer"))
        render_dashboard_css(&mut page)
        // The next-step panel is the conclusion; the counters below it are only
        // the evidence for it. Priority rules live in web/src/next_step.ch.
        // THE ONBOARDING GATE (7.1.20).  A signed-in learner whose onboarding is
        // incomplete is sent to /onboarding.  __ulGate answers rather than
        // navigating, and THIS page is what acts on the answer -- see the note
        // in session_js.ch for why the helper must not redirect on its own.
        render_session_js(&mut page)

        #html {
            {render_nav_bar(&mut page)}
            {render_onboarding_gate(&mut page)}

            <div class="container" id="main-content" style="max-width: 1200px; margin: 0 auto; padding: 2rem;">
                <div class="wd-head">
                    <H1>Dashboard</H1>
                    <Text muted={true}>Where you are, and what to do next</Text>
                </div>

                {render_next_step(&mut page)}

                <div class="wd-grid-four">
                    <Card>
                        <CardBody>
                            <Text muted={true}>Concepts in {course_id}</Text>
                            <Text style="font-size: 2rem; font-weight: bold;">{cov.concepts_total}</Text>
                        </CardBody>
                    </Card>
                    <Card>
                        <CardBody>
                            <Text muted={true}>Read</Text>
                            <Text style="font-size: 2rem; font-weight: bold; color: var(--primary);">{cov.concepts_started}</Text>
                        </CardBody>
                    </Card>
                    <Card>
                        <CardBody>
                            <Text muted={true}>Learned</Text>
                            <Text style="font-size: 2rem; font-weight: bold; color: var(--accent);">{cov.concepts_mastered}</Text>
                        </CardBody>
                    </Card>
                    <Card>
                        <CardBody>
                            <Text muted={true}>Review due</Text>
                            <Text style="font-size: 2rem; font-weight: bold; color: var(--destructive);">{due_count}</Text>
                        </CardBody>
                    </Card>
                </div>

                <div class="wd-grid-two">
                    <Card>
                        <CardHeader>
                            <CardTitle>What am I doing</CardTitle>
                        </CardHeader>
                        <CardBody>
                            <Text muted={true}>Courses you have opened: <span id="wd-courses-count">-</span></Text>
                            <div id="wd-courses" aria-live="polite"></div>
                        </CardBody>
                    </Card>
                    <Card>
                        <CardHeader>
                            <CardTitle>Which quizzes I failed</CardTitle>
                        </CardHeader>
                        <CardBody>
                            <Text muted={true}>Distinct questions you got wrong: <span id="wd-failures-count">-</span></Text>
                            <div id="wd-failures" aria-live="polite"></div>
                        </CardBody>
                    </Card>
                </div>

                <div style="margin-bottom: 2rem;">
                    <Card>
                        <CardHeader>
                            <CardTitle>A suggested next step</CardTitle>
                        </CardHeader>
                        <CardBody>
                            <Text muted={true}>From what is due, and the time you study best.</Text>
                            <div id="wd-rec-items" aria-live="polite"></div>
                            <div id="wd-rec-time" aria-live="polite"></div>
                        </CardBody>
                    </Card>
                </div>

                <div class="wd-grid-side">
                    <Card>
                        <CardHeader>
                            <CardTitle>Knowledge Health</CardTitle>
                        </CardHeader>
                        <CardBody>
                            <div style="margin-bottom: 1rem;">
                                <Text>Course progress</Text>
                                <Progress value={cov.progress_percentage} max={100} variant="success" />
                                <Caption>{cov.concepts_started} of {cov.concepts_total} concepts read</Caption>
                            </div>
                            <div class={score_class}>
                                <p class="score-empty-note">Open a lesson and these three measures will appear here.</p>
                                <div class="score-row" style="margin-bottom: 1rem;">
                                    <Text>Mastery (of what you have read)</Text>
                                    <Progress value={cov.mastery_percentage} max={100} variant="info" />
                                    <Caption>{cov.mastery_percentage}% learned</Caption>
                                </div>
                                <div class="score-row" style="margin-bottom: 1rem;">
                                    <Text>Depth Score</Text>
                                    <Progress value={depth_as_int} max={100} variant="info" />
                                    <Caption>{depth}% understanding</Caption>
                                </div>
                                <div class="score-row">
                                    <Text>Breadth Score</Text>
                                    <Progress value={breadth_as_int} max={100} variant="accent" />
                                    <Caption>{breadth}% coverage</Caption>
                                </div>
                            </div>
                        </CardBody>
                    </Card>

                    <Card>
                        <CardHeader>
                            <CardTitle>Review Queue</CardTitle>
                        </CardHeader>
                        <CardBody>
                            <div style="margin-bottom: 1rem;">
                                <span class="queue-badge queue-new">New: {new_count}</span>
                            </div>
                            <div style="margin-bottom: 1rem;">
                                <span class="queue-badge queue-due">Due: {due_count}</span>
                            </div>
                            <div>
                                <span class="queue-badge queue-mastered">Mastered: {health.mastered}</span>
                            </div>
                            <div style="margin-top: 1rem;">
                                <a href="/review" class="my-link">Start a review session</a>
                            </div>
                        </CardBody>
                    </Card>
                </div>
            </div>

            <button class="back-to-top" id="back-to-top" onclick="window.scrollTo({top:0,behavior:'smooth'})" aria-label="Back to top">↑ Top</button>
        }

        // One suggested action from what is due and the learner's own session
        // history (5.1.20) - not a separate "recommendations" page.
        render_dashboard_js(&mut page)

        var html_out = page.toString()
        var bv = html_out.to_view()
        return underlayer_web::send_html(&html_out)
    }

}
