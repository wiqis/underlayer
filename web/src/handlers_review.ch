// underlayer_web — Review session handlers.
using std::string
using std::string_view
using std::vector
using underlayer_db::DbClient
using underlayer_models::ReviewItem
using underlayer_models::ConceptState
using underlayer_learning::ReviewState

public namespace underlayer_web {

    // 5.1.1-5.1.5: Review session types via mode parameter
    // mode=new (5.1.1), due (5.1.2), cram (5.1.3), targeted (5.1.4), weakness (5.1.5)
    public func handle_review_start(db : *DbClient, courses_dir : &string, req : &http::Request) : http::Response {
        // 5.1.19: resolve the learner from the bearer token only. No anonymous
        // "demo" fallback — otherwise anonymous sessions and ratings would be
        // written to a shared learner and pollute real progress data.
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        }
        var course_id = string("elf")

        // G4: an energy check-in and a chosen duration travel with the start
        // request. They are additive fields in the same POST body; a caller
        // that sends none gets the historical defaults. The values are
        // whitelisted here and persisted through g_state.ch, never inferred
        // from a timer.
        var energy_before = string("okay")
        var duration_minutes : i64 = 10
        var start_body = read_body(req)
        if(start_body.size() > 0) {
            var spr = json::parse(start_body.to_view())
            if(spr is std::Result.Ok) {
                var Ok(sj) = spr else unsafe { unreachable }
                var eb = json_get_str(&sj, "energy_before")
                if(eb.size() > 0) { energy_before = eb }
                var dm = json_get_int(&sj, "duration_minutes") as i64
                if(dm >= 5 && dm <= 120) { duration_minutes = dm }
            }
        }
        var allowed_energy = string("ready okay low-energy")
        if(!allowed_energy.contains(&energy_before.to_view())) { energy_before = string("okay") }

        // Check for mode parameter (5.1.1-5.1.5)
        var q_mode = string("mode")
        var mode_v = sv_or_empty(req.query.get(std::str.make_view(q_mode.to_view())))
        var mode = string("due")
        if(mode_v.size() > 0) {
            mode = sv_to_string(&mode_v)
        }

        // Check for targeted concept (5.1.4)
        var q_concept = string("concept_id")
        var concept_v = sv_or_empty(req.query.get(std::str.make_view(q_concept.to_view())))

        // 2.4.21: lazily seed review items so the queue is never permanently empty
        underlayer_repository::seed_review_items(db, &learner_id, &course_id)

        var due_items : std::vector<underlayer_models::ReviewItem> = underlayer_repository::get_due_review_items(db, &learner_id, &course_id, 10)

        // 5.1.3: Cramming mode — return all review items (ignore next_review)
        if(mode.equals(string("cram"))) {
            due_items = underlayer_repository::get_all_review_items(db, &learner_id, &course_id, 50)
        }
        // 1.2.28: Lightning mode — only new items (never reviewed)
        if(mode.equals(string("lightning"))) {
            var filtered = std::vector<underlayer_models::ReviewItem>()
            var fi : size_t = 0
            while(fi < due_items.size()) {
                var item = due_items.at_ref(fi)
                if(item.reps == 0) {
                    var copy = underlayer_models::ReviewItem::make()
                    copy.id = item.id.copy()
                    copy.learner_id = item.learner_id.copy()
                    copy.concept_id = item.concept_id.copy()
                    copy.course_id = item.course_id.copy()
                    copy.item_type = item.item_type.copy()
                    copy.front = item.front.copy()
                    copy.back = item.back.copy()
                    copy.difficulty = item.difficulty
                    copy.stability = item.stability
                    copy.retrievability = item.retrievability
                    copy.next_review = item.next_review
                    copy.last_review = item.last_review
                    copy.reps = item.reps
                    copy.lapses = item.lapses
                    copy.ease_factor = item.ease_factor
                    filtered.push(copy)
                }
                fi = fi + 1
            }
            due_items = filtered
        }
        // 1.2.29: Review mode — only due items (already reviewed, no new)
        if(mode.equals(string("review"))) {
            var filtered = std::vector<underlayer_models::ReviewItem>()
            var fi : size_t = 0
            while(fi < due_items.size()) {
                var item = due_items.at_ref(fi)
                if(item.reps > 0) {
                    var copy = underlayer_models::ReviewItem::make()
                    copy.id = item.id.copy()
                    copy.learner_id = item.learner_id.copy()
                    copy.concept_id = item.concept_id.copy()
                    copy.course_id = item.course_id.copy()
                    copy.item_type = item.item_type.copy()
                    copy.front = item.front.copy()
                    copy.back = item.back.copy()
                    copy.difficulty = item.difficulty
                    copy.stability = item.stability
                    copy.retrievability = item.retrievability
                    copy.next_review = item.next_review
                    copy.last_review = item.last_review
                    copy.reps = item.reps
                    copy.lapses = item.lapses
                    copy.ease_factor = item.ease_factor
                    filtered.push(copy)
                }
                fi = fi + 1
            }
            due_items = filtered
        }
        // 5.1.7: Speed review — timed reviews (3 seconds per item)
        var time_per_item = 0
        if(mode.equals(string("speed"))) {
            time_per_item = 3
        }
        // 5.1.8: Deep review — with explanations and context
        var include_explanations = false
        if(mode.equals(string("deep"))) {
            include_explanations = true
        }
        // 5.1.9: Mixed mode — learn new + review old (default, no filtering)
        // 5.1.10: Custom review — user-selected items (via item_ids query param)
        if(mode.equals(string("custom"))) {
            var q_items = string("item_ids")
            var items_v = sv_or_empty(req.query.get(std::str.make_view(q_items.to_view())))
            if(items_v.size() > 0) {
                var items_str = sv_to_string(&items_v)
                var filtered = std::vector<underlayer_models::ReviewItem>()
                var fi : size_t = 0
                while(fi < due_items.size()) {
                    var item = due_items.at_ref(fi)
                    // Simple substring match to check if this item is in the list
                    var item_copy = item.id.copy()
                    var items_copy = items_str.copy()
                    var found = false
                    if(items_copy.size() >= item_copy.size()) {
                        var ti : size_t = 0
                        while(ti <= items_copy.size() - item_copy.size()) {
                            var match = true
                            var qi : size_t = 0
                            while(qi < item_copy.size()) {
                                if(items_copy.at(ti + qi) != item_copy.at(qi)) { match = false }
                                qi = qi + 1
                            }
                            if(match) { found = true }
                            ti = ti + 1
                        }
                    }
                    if(found) {
                        var copy = underlayer_models::ReviewItem::make()
                        copy.id = item.id.copy()
                        copy.learner_id = item.learner_id.copy()
                        copy.concept_id = item.concept_id.copy()
                        copy.course_id = item.course_id.copy()
                        copy.item_type = item.item_type.copy()
                        copy.front = item.front.copy()
                        copy.back = item.back.copy()
                        copy.difficulty = item.difficulty
                        copy.stability = item.stability
                        copy.retrievability = item.retrievability
                        copy.next_review = item.next_review
                        copy.last_review = item.last_review
                        copy.reps = item.reps
                        copy.lapses = item.lapses
                        copy.ease_factor = item.ease_factor
                        filtered.push(copy)
                    }
                    fi = fi + 1
                }
                due_items = filtered
            }
        }
        // 5.1.4: Targeted review — filter to specific concept
        if(mode.equals(string("targeted")) && concept_v.size() > 0) {
            var target_concept = sv_to_string(&concept_v)
            var filtered = std::vector<underlayer_models::ReviewItem>()
            var fi : size_t = 0
            while(fi < due_items.size()) {
                var item = due_items.at_ref(fi)
                if(item.concept_id.equals(&target_concept)) {
                    var copy = underlayer_models::ReviewItem::make()
                    copy.id = item.id.copy()
                    copy.learner_id = item.learner_id.copy()
                    copy.concept_id = item.concept_id.copy()
                    copy.course_id = item.course_id.copy()
                    copy.item_type = item.item_type.copy()
                    copy.front = item.front.copy()
                    copy.back = item.back.copy()
                    copy.difficulty = item.difficulty
                    copy.stability = item.stability
                    copy.retrievability = item.retrievability
                    copy.next_review = item.next_review
                    copy.last_review = item.last_review
                    copy.reps = item.reps
                    copy.lapses = item.lapses
                    copy.ease_factor = item.ease_factor
                    filtered.push(copy)
                }
                fi = fi + 1
            }
            due_items = filtered
        }
        // 5.1.5: Weakness repair — get states, find weak concepts, filter items
        if(mode.equals(string("weakness"))) {
            var states = underlayer_repository::get_all_concept_states(db, &learner_id, &course_id)
            var weak_concepts = std::vector<std::string>()
            var si : size_t = 0
            while(si < states.size()) {
                var state = states.at_ref(si)
                if(state.attempts > 0) {
                    var accuracy = (state.correct as f64) / (state.attempts as f64)
                    if(accuracy < 0.6) {
                        weak_concepts.push(state.concept_id.copy())
                    }
                }
                si = si + 1
            }
            var filtered = std::vector<underlayer_models::ReviewItem>()
            var fi : size_t = 0
            while(fi < due_items.size()) {
                var item = due_items.at_ref(fi)
                var wi : size_t = 0
                while(wi < weak_concepts.size()) {
                    var wc_ptr = weak_concepts.at_ref(wi)
                    var wc_copy = wc_ptr.copy()
                    if(item.concept_id.equals(&wc_copy)) {
                        var copy = underlayer_models::ReviewItem::make()
                        copy.id = item.id.copy()
                        copy.learner_id = item.learner_id.copy()
                        copy.concept_id = item.concept_id.copy()
                        copy.course_id = item.course_id.copy()
                        copy.item_type = item.item_type.copy()
                        copy.front = item.front.copy()
                        copy.back = item.back.copy()
                        copy.difficulty = item.difficulty
                        copy.stability = item.stability
                        copy.retrievability = item.retrievability
                        copy.next_review = item.next_review
                        copy.last_review = item.last_review
                        copy.reps = item.reps
                        copy.lapses = item.lapses
                        copy.ease_factor = item.ease_factor
                        filtered.push(copy)
                    }
                    wi = wi + 1
                }
                fi = fi + 1
            }
            due_items = filtered
        }

        var now = underlayer_core::current_timestamp()
        var session_id = underlayer_core::int_to_string(now)
        underlayer_repository::create_session(db, &session_id, &learner_id, now)
        save_review_energy_start(db, &session_id, &learner_id, &energy_before, duration_minutes)

        var body = std::string("{\"session_id\":\"")
        body.append_string(&session_id)
        body.append_view("\",\"items\":[")
        var i : size_t = 0
        while(i < due_items.size()) {
            if(i > 0) { body.append_view(",") }
            var item = due_items.at_ref(i)
            body.append_view("{\"id\":\"")
            body.append_string(&item.id)
            body.append_view("\",\"concept\":\"")
            body.append_string(&item.concept_id)
            body.append_view("\",\"type\":\"")
            body.append_string(&item.item_type)
            body.append_view("\",\"front\":\"")
            body.append_string(&item.front)
            body.append_view("\",\"back\":\"")
            body.append_string(&item.back)
            body.append_view("\"}")
            i = i + 1
        }
        body.append_view("],\"total\":")
        var total_str = underlayer_core::int_to_string(due_items.size() as i64)
        body.append_string(&total_str)
        body.append_view(",\"started_at\":")
        body.append_string(&session_id)
        // 1.2.15: Estimated time remaining (~30s per item)
        var est_secs : i64 = (due_items.size() as i64) * 30
        body.append_view(",\"est_seconds_remaining\":")
        var est_out = underlayer_core::int_to_string(est_secs)
        body.append_string(&est_out)
        body.append_view(",\"mode\":\"")
        body.append_string(&mode)
        body.append_view("\",\"break_reminder_seconds\":1500")
        body.append_view(",\"auto_save_interval_seconds\":30")
        // G4: 80% of the learner's chosen duration, in seconds. The server
        // only reports the point; the client chooses when to offer a break.
        body.append_view(",\"energy_before\":\"")
        body.append_string(&energy_before)
        body.append_view("\",\"chosen_duration_minutes\":")
        var dur_out = underlayer_core::int_to_string(duration_minutes)
        body.append_string(&dur_out)
        body.append_view(",\"break_after_seconds\":")
        var break_at : i64 = duration_minutes * 60 * 80 / 100
        var br_out = underlayer_core::int_to_string(break_at)
        body.append_string(&br_out)
        body.append_view(",\"time_per_item_seconds\":")
        var tpi_out = underlayer_core::int_to_string(time_per_item as i64)
        body.append_string(&tpi_out)
        body.append_view(",\"include_explanations\":")
        if(include_explanations) { body.append_view("true") } else { body.append_view("false") }
        body.append_view(",\"session_length_suggestion\":")
        // 1.2.26: Suggest session length based on energy level
        var q_energy = string("energy")
        var energy_v = sv_or_empty(req.query.get(std::str.make_view(q_energy.to_view())))
        if(energy_v.size() > 0) {
            var energy = sv_to_string(&energy_v)
            if(energy.equals(string("high"))) { body.append_view("1800") }
            else if(energy.equals(string("medium"))) { body.append_view("900") }
            else if(energy.equals(string("low"))) { body.append_view("300") }
            else { body.append_view("900") }
        } else {
            body.append_view("900")
        }
        body.append_view("}")
        return send_json_str(&body)
    }

    public func handle_review_submit(db : *DbClient, req : &mut http::Request) : http::Response {
        // Accept BOTH query params and a JSON body — the review page posts a
        // JSON body ({concept_id, rating, course_id, time_spent}); API consumers
        // may use query params. Body fields fill any param that is missing.
        var q_cid = string("concept_id")
        var q_crsid = string("course_id")
        var q_rat = string("rating")
        var q_sid = string("session_id")
        var q_time = string("time_spent_ms")
        var cid_v = sv_or_empty(req.query.get(std::str.make_view(q_cid.to_view())))
        var crsid_v = sv_or_empty(req.query.get(std::str.make_view(q_crsid.to_view())))
        var rat_v = sv_or_empty(req.query.get(std::str.make_view(q_rat.to_view())))
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        var time_v = sv_or_empty(req.query.get(std::str.make_view(q_time.to_view())))

        var body_concept = string()
        var body_course = string()
        var body_rating = string()
        var body_session = string()
        var body_time = string()
        var body_str = read_body(req)
        if(body_str.size() > 0) {
            var parse_result = json::parse(body_str.to_view())
            if(parse_result is std::Result.Ok) {
                var Ok(parsed) = parse_result else unsafe { unreachable }
                body_concept = json_get_str_or_num(&parsed, "concept_id")
                body_course = json_get_str_or_num(&parsed, "course_id")
                body_rating = json_get_str_or_num(&parsed, "rating")
                body_session = json_get_str_or_num(&parsed, "session_id")
                // Accept both time_spent and time_spent_ms (the review page
                // sends seconds; the API documents milliseconds).
                body_time = json_get_str_or_num(&parsed, "time_spent_ms")
                if(body_time.size() == 0) {
                    var tsec = json_get_str_or_num(&parsed, "time_spent")
                    if(tsec.size() > 0) {
                        var tsec_v = tsec.to_view()
                        var tsec_i = underlayer_repository::parse_i64(tsec_v)
                        var tms = tsec_i * 1000
                        body_time = underlayer_core::int_to_string(tms)
                    }
                }
            }
        }
        if(cid_v.size() == 0) { cid_v = body_concept.to_view() }
        if(crsid_v.size() == 0) { crsid_v = body_course.to_view() }
        if(rat_v.size() == 0) { rat_v = body_rating.to_view() }
        if(sid_v.size() == 0) { sid_v = body_session.to_view() }
        if(time_v.size() == 0) { time_v = body_time.to_view() }
        if(cid_v.size() == 0 || crsid_v.size() == 0 || rat_v.size() == 0) {
            var err_msg = string("missing concept_id, course_id, or rating (query params or JSON body)")
            return send_error(400u, &err_msg)
        }
        var concept_id = sv_to_string(&cid_v)
        var course_id = sv_to_string(&crsid_v)
        var rating_str = sv_to_string(&rat_v)
        // 5.1.19: resolve the learner from the bearer token only. No anonymous
        // "demo" fallback — anonymous ratings must not pollute learner data.
        var learner_id = auth_get_learner_id(db, &*req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        }

        var rating : int = 3
        if(rating_str.equals(string("again")) || rating_str.equals(string("1"))) { rating = 1 }
        if(rating_str.equals(string("hard")) || rating_str.equals(string("2"))) { rating = 2 }
        if(rating_str.equals(string("good")) || rating_str.equals(string("3"))) { rating = 3 }
        if(rating_str.equals(string("easy")) || rating_str.equals(string("4"))) { rating = 4 }

        var state = underlayer_repository::get_concept_state(db, &learner_id, &concept_id, &course_id)
        state.learner_id = learner_id.copy()
        state.concept_id = concept_id.copy()
        state.course_id = course_id.copy()

        // G3: the learner's saved FSRS parameters, not shipped defaults.
        var fsrs_settings = underlayer_web::load_effective_fsrs(db, &learner_id)
        var params = fsrs_settings.params

        // THE STORED FSRS MEMORY, NOT A FRESH CARD.
        //
        // This block used to read:
        //
        //   rs.stability = 1.0
        //   rs.reps      = state.attempts
        //   rs.lapses    = state.attempts - state.correct
        //   rs.elapsed_days = 0
        //
        // `concept_states` has attempts, correct, streak and two timestamps. It
        // has no stability, and there is no field in it from which stability can
        // be recovered -- stability is an output of the scheduler, not a count
        // of anything the learner did. So it was set to 1.0, a literal, on every
        // single rating.
        //
        // That is fatal, because fsrs_next_stability is
        //
        //   s_new = S * exp(w16 * S^(-w17))
        //
        // which is strictly increasing in S. Handing it S = 1.0 every time
        // means it can only ever return its S = 1.0 answer: stability froze at
        // 1.25 from the second review onward, and a concept the learner had
        // recalled correctly eight times never got an interval longer than one
        // day. Measured, eight consecutive "Good" ratings:
        //
        //   1: stability 0.19  interval 3
        //   2: stability 1.25  interval 1
        //   3..8: stability 1.25  interval 1     (unchanged)
        //
        // The scheduler was correct and was being handed a new card every time.
        //
        // `review_items` is where that memory is stored -- it has carried a
        // stability column since the table was created, and the three existing
        // read functions all select it. It was simply never read on the write
        // path, so this now reads it via get_review_item_by_concept.
        //
        // The fallbacks matter and are deliberate. A concept with no review item
        // is genuinely new, so reps 0 and stability 0.0 -- which sends
        // fsrs_update_state down its `state.reps == 0` new-card branch, where
        // init_stability and the graduation steps apply. That branch is the
        // correct path for a first review and it was being skipped for every
        // concept, including first ones.
        var stored = underlayer_repository::get_review_item_by_concept(db, &learner_id, &course_id, &concept_id)
        var rs = ReviewState::make()
        rs.difficulty = state.difficulty_rating
        if(rs.difficulty < 1.0) { rs.difficulty = 5.0 }
        if(rs.difficulty > 10.0) { rs.difficulty = 5.0 }
        if(stored.id.size() > 0) {
            rs.stability = stored.stability
            if(rs.stability < 0.01) { rs.stability = 0.0 }
            rs.reps = stored.reps
            rs.lapses = stored.lapses
            rs.ease_factor = stored.ease_factor
            if(rs.ease_factor < 1.3) { rs.ease_factor = 2.5 }
            if(rs.ease_factor > 3.0) { rs.ease_factor = 3.0 }
            // How long the learner actually waited, which is what retrievability
            // is a function of. Previously a literal 0, so R was always 1.0 and
            // the difficulty/stability drift never saw a lapse in memory.
            var waited = underlayer_core::current_timestamp() - stored.next_review
            if(waited < 0) { waited = 0 }
            rs.elapsed_days = (waited / 86400) as i64
            rs.scheduled_days = state.next_review - state.last_studied
            if(rs.scheduled_days < 0) { rs.scheduled_days = 0 }
        } else {
            // No stored item: a first review. reps 0 takes the new-card branch.
            rs.stability = 0.0
            rs.reps = 0
            rs.lapses = 0
            rs.elapsed_days = 0
            rs.scheduled_days = 0
        }

        var new_rs = underlayer_learning::fsrs_update_state(&params, &rs, rating)

        state.attempts = state.attempts + 1
        if(rating >= 3) { state.correct = state.correct + 1 }
        if(rating >= 3) { state.streak = state.streak + 1 } else { state.streak = 0 }
        state.last_studied = underlayer_core::current_timestamp()
        state.next_review = state.last_studied + new_rs.scheduled_days
        state.difficulty_rating = new_rs.difficulty

        if(new_rs.reps == 1) { state.status = string("learning") }
        else if(new_rs.lapses > 0) { state.status = string("reviewing") }
        else if(new_rs.reps >= 5 && state.streak >= 3) { state.status = string("mastered") }
        else { state.status = string("reviewing") }

        underlayer_repository::upsert_concept_state(db, &state)
        underlayer_repository::record_activity(db, &learner_id)
        underlayer_repository::run_achievement_checks(db, &learner_id)

        // WRITE THE SCHEDULER'S OUTPUT BACK. Without this the stability that
        // fsrs_update_state just computed is returned to the caller and then
        // discarded, so the next rating would read the same stale row again --
        // the read fix above would have no effect, because nothing would have
        // changed between the two calls.
        if(stored.id.size() > 0) {
            stored.stability = new_rs.stability
            stored.difficulty = new_rs.difficulty
            stored.ease_factor = new_rs.ease_factor
            stored.next_review = state.next_review
            stored.last_review = state.last_studied
            stored.reps = new_rs.reps
            stored.lapses = new_rs.lapses
            underlayer_repository::update_review_item(db, &stored)
        } else {
            // FIRST RATING ON THIS CONCEPT, SO NO ROW EXISTS YET.
            //
            // This branch is load-bearing and its absence is why the first
            // version of the read fix appeared to do nothing: every rating was
            // still scheduled as a new card. seed_review_items only creates rows
            // for concepts with `attempts > 0`, and `attempts` is incremented
            // AFTER this point in the handler -- so on the first rating there is
            // no row to read and no row to update, and the computed stability
            // was returned to the caller and thrown away.
            //
            // Measured with the read fix but not this: ten consecutive "Good"
            // ratings, and reps stayed at 1 and the interval at 3 days for all
            // ten. The lookup found nothing, every call took the new-card
            // branch, and nothing was ever persisted.
            //
            // So the first rating INSERTS the row, carrying the scheduler's
            // output. The id matches the convention seed_review_items uses
            // (`<learner>_<course>_<concept>`) so the later INSERT OR IGNORE in
            // the seeding pass cannot create a second row for the same concept.
            // UI-5-03: derive the card's question and answer from the verified
            // manifest text exactly the way repository/src/review_seed.ch
            // does. Without this the first card had empty front/back and the
            // learner was asked to rate recall against a blank prompt.
            var courses_dir = request_courses_dir()
            var course = underlayer_repository::load_course(&courses_dir, &course_id)
            var concept_title = string()
            var concept_desc = string()
            var vi : size_t = 0
            while(vi < course.concepts.size()) {
                var cv = course.concepts.at_ref(vi)
                if(cv.id.equals(&concept_id)) {
                    concept_title = cv.title.copy()
                    concept_desc = cv.description.copy()
                }
                vi = vi + 1
            }
            if(concept_title.size() == 0) { concept_title = concept_id.copy() }
            if(concept_desc.size() == 0) {
                concept_desc = string("Recall the key facts about ")
                concept_desc.append_string(&concept_title)
                concept_desc.append_view(".")
            }
            var fresh = underlayer_models::ReviewItem::make()
            var fresh_id = learner_id.copy()
            fresh_id.append_view("_")
            fresh_id.append_string(&course_id)
            fresh_id.append_view("_")
            fresh_id.append_string(&concept_id)
            fresh.id = fresh_id
            fresh.learner_id = learner_id.copy()
            fresh.concept_id = concept_id.copy()
            fresh.course_id = course_id.copy()
            fresh.item_type = string("recall")
            var front = string("Explain in your own words: ")
            front.append_string(&concept_title)
            fresh.front = front
            var back = string()
            back.append_string(&concept_desc)
            back.append_view(" (")
            back.append_string(&concept_title)
            back.append_view(")")
            fresh.back = back
            fresh.stability = new_rs.stability
            fresh.difficulty = new_rs.difficulty
            fresh.ease_factor = new_rs.ease_factor
            fresh.retrievability = 1.0
            fresh.next_review = state.next_review
            fresh.last_review = state.last_studied
            fresh.reps = new_rs.reps
            fresh.lapses = new_rs.lapses
            underlayer_repository::insert_review_item(db, &fresh)
        }

        // 1.2.16: Compute session accuracy from state
        var session_accuracy : f64 = 0.0
        if(state.attempts > 0) {
            session_accuracy = (state.correct as f64) / (state.attempts as f64)
        }
        // 1.2.17: Current streak from state
        var current_streak = state.streak

        // Record session item if session_id provided (1.2.6, 1.2.7)
        if(sid_v.size() > 0) {
            var session_id = sv_to_string(&sid_v)
            var time_spent : i64 = 0
            if(time_v.size() > 0) {
                time_spent = underlayer_repository::parse_i64(time_v)
            }
            underlayer_repository::record_session_item(db, &session_id, &concept_id, rating, time_spent)
        }

        var resp = string("{\"status\":\"ok\",\"rating\":")
        var rating_out = underlayer_core::int_to_string(rating as i64)
        resp.append_string(&rating_out)
        resp.append_view(",\"next_interval\":")
        var interval_out = underlayer_core::int_to_string(new_rs.scheduled_days)
        resp.append_string(&interval_out)
        resp.append_view(",\"streak\":")
        var streak_out = underlayer_core::int_to_string(state.streak as i64)
        resp.append_string(&streak_out)
        resp.append_view(",\"new_status\":\"")
        resp.append_string(&state.status)
        resp.append_view("\"")
        // 1.1.15: Include ease_factor in response
        resp.append_view(",\"ease_factor\":")
        var ef_out = underlayer_learning::f64_to_string(new_rs.ease_factor)
        resp.append_string(&ef_out)
        // 1.1.29: Why-this-interval explanation
        resp.append_view(",\"stability\":")
        var stab_out = underlayer_learning::f64_to_string(new_rs.stability)
        resp.append_string(&stab_out)
        resp.append_view(",\"difficulty\":")
        var diff_out = underlayer_learning::f64_to_string(new_rs.difficulty)
        resp.append_string(&diff_out)
        resp.append_view(",\"reps\":")
        var reps_out = underlayer_core::int_to_string(new_rs.reps as i64)
        resp.append_string(&reps_out)
        resp.append_view(",\"lapses\":")
        var lapses_out = underlayer_core::int_to_string(new_rs.lapses as i64)
        resp.append_string(&lapses_out)
        resp.append_view(",\"interval_days\":")
        resp.append_string(&interval_out)
        // 1.2.16: Session accuracy (real-time)
        var acc_out = underlayer_learning::f64_to_string(session_accuracy)
        resp.append_view(",\"session_accuracy\":")
        resp.append_string(&acc_out)
        // 1.2.17: Current streak
        resp.append_view(",\"current_streak\":")
        var cs_out = underlayer_core::int_to_string(current_streak as i64)
        resp.append_string(&cs_out)
        // P2 4.2.16/4.2.17: Mistake pattern + personalized feedback
        var pattern_states = std::vector<underlayer_models::ConceptState>()
        pattern_states.push(state)
        var patterns = underlayer_learning::detect_mistake_patterns(&pattern_states)
        var none_pat = string("none")
        var feedback = string()
        if(patterns.size() > 0) {
            var p0 = patterns.at_ref(0)
            resp.append_view(",\"mistake_pattern\":\"")
            resp.append_string(&p0.pattern)
            resp.append_view("\"")
            feedback = underlayer_learning::personalized_feedback(p0)
        } else {
            resp.append_view(",\"mistake_pattern\":\"")
            resp.append_string(&none_pat)
            resp.append_view("\"")
        }
        resp.append_view(",\"personalized_feedback\":\"")
        var fb_escaped = underlayer_core::json_escape(&feedback.to_view())
        resp.append_string(&fb_escaped)
        resp.append_view("\"}")
        return send_json_str(&resp)
    }

    public func handle_review_end(db : *DbClient, req : &http::Request) : http::Response {
        var q_sid = string("session_id")
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        if(sid_v.size() == 0) {
            var err_msg = string("missing query param: session_id")
            return send_error(400u, &err_msg)
        }
        var session_id = sv_to_string(&sid_v)
        var guard = require_own_session(db, req, &session_id)
        if(guard is std::Option.Some) {
            var Some(refusal) = guard else unsafe { unreachable }
            return refusal
        }
        underlayer_repository::finish_session(db, &session_id, 0, 0)

        var resp = string("{\"status\":\"ok\",\"session_id\":\"")
        resp.append_string(&session_id)
        resp.append_view("\"}")
        return send_json_str(&resp)
    }

    public func handle_review_due(db : *DbClient, courses_dir : &string, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) { learner_id = string("demo") }
        var course_id = string("elf")
        // G3: the due queue is the scheduling consumer that makes a saved
        // desired retention observable. An item is due when its current FSRS
        // retrievability has fallen below the learner's target; the daily cap
        // bounds how many are returned. Both come from the stored row, so a
        // 0.90 -> 0.85 change alters the count after re-login.
        var fsrs_settings = underlayer_web::load_effective_fsrs(db, &learner_id)
        var limit = fsrs_settings.daily_review_cap
        if(limit < 1) { limit = 20 }
        var fetch_limit = limit * 20
        if(fetch_limit > 500) { fetch_limit = 500 }

        // 2.4.21: lazily seed review items so the queue is never permanently empty
        underlayer_repository::seed_review_items(db, &learner_id, &course_id)

        var due_items = underlayer_repository::get_due_review_items(db, &learner_id, &course_id, fetch_limit)
        var now = underlayer_core::current_timestamp()
        var body = std::string("{\"items\":[")
        var i : size_t = 0
        var included : int = 0
        while(i < due_items.size() && included < limit) {
            var item = due_items.at_ref(i)
            var rs = underlayer_learning::ReviewState::make()
            rs.stability = item.stability
            var elapsed_days : f64 = 0.0
            if(now > item.last_review) {
                elapsed_days = ((now - item.last_review) as f64) / 86400.0
            }
            var retrievability = underlayer_learning::fsrs_retrievability(&rs, elapsed_days)
            if(retrievability >= fsrs_settings.params.target_retention) {
                i = i + 1
                continue
            }
            if(included > 0) { body.append_view(",") }
            body.append_view("{\"id\":\"")
            body.append_string(&item.id)
            body.append_view("\",\"concept\":\"")
            body.append_string(&item.concept_id)
            body.append_view("\",\"type\":\"")
            body.append_string(&item.item_type)
            body.append_view("\",\"front\":\"")
            body.append_string(&item.front)
            body.append_view("\",\"back\":\"")
            body.append_string(&item.back)
            body.append_view("\"}")
            included = included + 1
            i = i + 1
        }
        // UI-5-05: total is the shared definition, so the number here, on the
        // dashboard, in /api/progress and on the course landing agree.
        body.append_view("],\"total\":")
        var total_str = underlayer_core::int_to_string(count_due_reviews(db, &learner_id, &course_id) as i64)
        body.append_string(&total_str)
        body.append_view(",\"target_retention\":")
        var retention_str = underlayer_learning::f64_to_string(fsrs_settings.params.target_retention)
        body.append_string(&retention_str)
        body.append_view(",\"daily_review_cap\":")
        var cap_str = underlayer_core::int_to_string(limit as i64)
        body.append_string(&cap_str)
        body.append_view("}")
        return send_json_str(&body)
    }

    // ---- Session History (1.2.21, 1.2.22, 1.2.23, 1.2.24) ----
    public func handle_session_history(db : *DbClient, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) { learner_id = string("demo") }
        var sessions = underlayer_repository::get_learner_sessions(db, &learner_id, 20)

        var body = std::string("{\"sessions\":[")
        var i : size_t = 0
        while(i < sessions.size()) {
            if(i > 0) { body.append_view(",") }
            var s = sessions.at_ref(i)
            body.append_view("{\"id\":\"")
            body.append_string(&s.id)
            body.append_view("\",\"start_time\":")
            var st_str = underlayer_core::int_to_string(s.start_time)
            body.append_string(&st_str)
            body.append_view(",\"end_time\":")
            var et_str = underlayer_core::int_to_string(s.end_time)
            body.append_string(&et_str)
            body.append_view(",\"type\":\"")
            body.append_string(&s.session_type)
            body.append_view("\",\"attempted\":")
            var ea_str = underlayer_core::int_to_string(s.exercises_attempted as i64)
            body.append_string(&ea_str)
            body.append_view(",\"correct\":")
            var ec_str = underlayer_core::int_to_string(s.exercises_correct as i64)
            body.append_string(&ec_str)
            // 1.2.23: Accuracy per session
            body.append_view(",\"accuracy\":")
            var acc : f64 = 0.0
            if(s.exercises_attempted > 0) {
                acc = (s.exercises_correct as f64) / (s.exercises_attempted as f64)
            }
            var acc_out = underlayer_learning::f64_to_string(acc)
            body.append_string(&acc_out)
            // 1.2.24: Speed per session (ms per exercise)
            body.append_view(",\"speed_ms\":")
            var elapsed = s.end_time - s.start_time
            var speed_ms : i64 = 0
            if(s.exercises_attempted > 0 && elapsed > 0) {
                speed_ms = elapsed * 1000 / (s.exercises_attempted as i64)
            }
            var speed_out = underlayer_core::int_to_string(speed_ms)
            body.append_string(&speed_out)
            body.append_view("}")
            i = i + 1
        }
        body.append_view("],\"trends\":{")
        // Compute trends across sessions
        if(sessions.size() >= 2) {
            var first = sessions.at_ref(0)
            var last = sessions.at_ref(sessions.size() - 1)
            var first_acc : f64 = 0.0
            var last_acc : f64 = 0.0
            if(first.exercises_attempted > 0) {
                first_acc = (first.exercises_correct as f64) / (first.exercises_attempted as f64)
            }
            if(last.exercises_attempted > 0) {
                last_acc = (last.exercises_correct as f64) / (last.exercises_attempted as f64)
            }
            var acc_trend = string("stable")
            if(last_acc > first_acc + 0.05) { acc_trend = string("improving") }
            else if(last_acc < first_acc - 0.05) { acc_trend = string("declining") }
            body.append_view("\"accuracy_trend\":\"")
            body.append_string(&acc_trend)
            body.append_view("\"")
        } else {
            body.append_view("\"accuracy_trend\":\"insufficient_data\"")
        }
        body.append_view("}}")
        return send_json_str(&body)
    }

    // ---- Session Detail (1.2.22) ----
    public func handle_session_detail(db : *DbClient, req : &http::Request) : http::Response {
        var q_sid = string("session_id")
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        if(sid_v.size() == 0) {
            var path = req.path.to_view()
            var segments = underlayer_core::path_segments(&path)
            if(segments.size() >= 2) {
                sid_v = *segments.at_ref(segments.size() - 1)
            }
        }
        if(sid_v.size() == 0) {
            var err_msg = string("missing session_id param or path segment")
            return send_error(400u, &err_msg)
        }
        var session_id = sv_to_string(&sid_v)
        var guard = require_own_session(db, req, &session_id)
        if(guard is std::Option.Some) {
            var Some(refusal) = guard else unsafe { unreachable }
            return refusal
        }

        var items = underlayer_repository::get_session_items(db, &session_id)
        var stats = underlayer_repository::get_session_stats(db, &session_id)

        var body = std::string("{\"session_id\":\"")
        body.append_string(&session_id)
        body.append_view("\",\"stats\":{\"total\":")
        var t_str = underlayer_core::int_to_string(stats.total_items as i64)
        body.append_string(&t_str)
        body.append_view(",\"correct\":")
        var c_str = underlayer_core::int_to_string(stats.correct_items as i64)
        body.append_string(&c_str)
        body.append_view(",\"time_ms\":")
        var tm_str = underlayer_core::int_to_string(stats.total_time_ms)
        body.append_string(&tm_str)
        body.append_view("},\"items\":[")
        var i : size_t = 0
        while(i < items.size()) {
            if(i > 0) { body.append_view(",") }
            var item = items.at_ref(i)
            body.append_view("{\"concept\":\"")
            body.append_string(&item.concept_id)
            body.append_view("\",\"rating\":")
            var r_str = underlayer_core::int_to_string(item.rating as i64)
            body.append_string(&r_str)
            body.append_view(",\"time_ms\":")
            var it_str = underlayer_core::int_to_string(item.time_spent_ms)
            body.append_string(&it_str)
            body.append_view(",\"at\":")
            var a_str = underlayer_core::int_to_string(item.reviewed_at)
            body.append_string(&a_str)
            body.append_view("}")
            i = i + 1
        }
        body.append_view("]}")
        return send_json_str(&body)
    }

    // ---- Session Pause (1.2.9) ----
    public func handle_session_pause(db : *DbClient, req : &http::Request) : http::Response {
        var q_sid = string("session_id")
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        if(sid_v.size() == 0) {
            var err_msg = string("missing query param: session_id")
            return send_error(400u, &err_msg)
        }
        var session_id = sv_to_string(&sid_v)
        var guard = require_own_session(db, req, &session_id)
        if(guard is std::Option.Some) {
            var Some(refusal) = guard else unsafe { unreachable }
            return refusal
        }
        underlayer_repository::pause_session(db, &session_id)
        var resp = string("{\"status\":\"ok\",\"session_id\":\"")
        resp.append_string(&session_id)
        resp.append_view("\",\"state\":\"paused\"}")
        return send_json_str(&resp)
    }

    // ---- Session Resume (1.2.10) ----
    public func handle_session_resume(db : *DbClient, req : &http::Request) : http::Response {
        var q_sid = string("session_id")
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        if(sid_v.size() == 0) {
            var err_msg = string("missing query param: session_id")
            return send_error(400u, &err_msg)
        }
        var session_id = sv_to_string(&sid_v)
        var guard = require_own_session(db, req, &session_id)
        if(guard is std::Option.Some) {
            var Some(refusal) = guard else unsafe { unreachable }
            return refusal
        }
        underlayer_repository::resume_session(db, &session_id)
        // Return items already reviewed so client can rebuild state
        var items = underlayer_repository::get_session_items(db, &session_id)
        var resp = string("{\"status\":\"ok\",\"session_id\":\"")
        resp.append_string(&session_id)
        resp.append_view("\",\"state\":\"active\",\"reviewed\":")
        var t_str = underlayer_core::int_to_string(items.size() as i64)
        resp.append_string(&t_str)
        resp.append_view("}")
        return send_json_str(&resp)
    }

    // ---- Session Abort (1.2.11) ----
    public func handle_session_abort(db : *DbClient, req : &http::Request) : http::Response {
        var q_sid = string("session_id")
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        if(sid_v.size() == 0) {
            var err_msg = string("missing query param: session_id")
            return send_error(400u, &err_msg)
        }
        var session_id = sv_to_string(&sid_v)
        var guard = require_own_session(db, req, &session_id)
        if(guard is std::Option.Some) {
            var Some(refusal) = guard else unsafe { unreachable }
            return refusal
        }
        underlayer_repository::abort_session(db, &session_id)
        var resp = string("{\"status\":\"ok\",\"session_id\":\"")
        resp.append_string(&session_id)
        resp.append_view("\",\"state\":\"aborted\"}")
        return send_json_str(&resp)
    }

    // ---- Session Undo (1.2.12) ----
    public func handle_session_undo(db : *DbClient, req : &http::Request) : http::Response {
        var q_sid = string("session_id")
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        if(sid_v.size() == 0) {
            var err_msg = string("missing query param: session_id")
            return send_error(400u, &err_msg)
        }
        var session_id = sv_to_string(&sid_v)
        var guard = require_own_session(db, req, &session_id)
        if(guard is std::Option.Some) {
            var Some(refusal) = guard else unsafe { unreachable }
            return refusal
        }
        var undone = underlayer_repository::undo_last_item(db, &session_id)
        if(!undone) {
            var err_msg2 = string("no items to undo")
            return send_error(404u, &err_msg2)
        }
        var resp = string("{\"status\":\"ok\",\"session_id\":\"")
        resp.append_string(&session_id)
        resp.append_view("\",\"undone\":true}")
        return send_json_str(&resp)
    }

    // ---- Session Skip (1.2.13) ----
    public func handle_session_skip(db : *DbClient, req : &http::Request) : http::Response {
        var q_sid = string("session_id")
        var q_cid = string("concept_id")
        var sid_v = sv_or_empty(req.query.get(std::str.make_view(q_sid.to_view())))
        var cid_v = sv_or_empty(req.query.get(std::str.make_view(q_cid.to_view())))
        if(sid_v.size() == 0 || cid_v.size() == 0) {
            var err_msg = string("missing query params: session_id, concept_id")
            return send_error(400u, &err_msg)
        }
        var session_id = sv_to_string(&sid_v)
        var guard = require_own_session(db, req, &session_id)
        if(guard is std::Option.Some) {
            var Some(refusal) = guard else unsafe { unreachable }
            return refusal
        }
        var concept_id = sv_to_string(&cid_v)
        underlayer_repository::skip_item(db, &session_id, &concept_id)
        var resp = string("{\"status\":\"ok\",\"session_id\":\"")
        resp.append_string(&session_id)
        resp.append_view("\",\"skipped\":\"")
        resp.append_string(&concept_id)
        resp.append_view("\"}")
        return send_json_str(&resp)
    }

    // 1.2.25: Session recommendations — suggest session type based on due items
    public func handle_session_recommendations(db : *DbClient, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) { learner_id = string("demo") }
        var course_id = string("elf")
        var due_items = underlayer_repository::get_due_review_items(db, &learner_id, &course_id, 50)
        var new_count : int = 0
        // UI-5-05: use the shared FSRS-filtered count for anything labelled
        // "due". The raw row count used to say 4 after a session where only 1
        // card was actually due.
        var review_count : int = count_due_reviews(db, &learner_id, &course_id)
        var i : size_t = 0
        while(i < due_items.size()) {
            var item = due_items.at_ref(i)
            if(item.reps == 0) { new_count = new_count + 1 }
            i = i + 1
        }
        var body = std::string("{\"due_count\":")
        var dc_str = underlayer_core::int_to_string(review_count as i64)
        body.append_view(dc_str.to_view())
        body.append_view(",\"new_count\":")
        var nc_str = underlayer_core::int_to_string(new_count as i64)
        body.append_view(nc_str.to_view())
        body.append_view(",\"review_count\":")
        var rc_str = underlayer_core::int_to_string(review_count as i64)
        body.append_view(rc_str.to_view())
        body.append_view(",\"recommendations\":[")
        // Recommend based on due items
        var first = true
        if(new_count > 0) {
            body.append_view("{\"type\":\"new\",\"label\":\"Learn New Concepts\",\"count\":")
            body.append_view(nc_str.to_view())
            body.append_view(",\"estimated_minutes\":")
            var est_new = underlayer_core::int_to_string((new_count * 2) as i64)
            body.append_view(est_new.to_view())
            body.append_view("}")
            first = false
        }
        if(review_count > 0) {
            if(!first) { body.append_view(",") }
            body.append_view("{\"type\":\"due\",\"label\":\"Review Due Items\",\"count\":")
            body.append_view(rc_str.to_view())
            body.append_view(",\"estimated_minutes\":")
            var est_rev = underlayer_core::int_to_string((review_count * 1) as i64)
            body.append_view(est_rev.to_view())
            body.append_view("}")
            first = false
        }
        if(new_count > 0 && review_count > 0) {
            if(!first) { body.append_view(",") }
            body.append_view("{\"type\":\"mixed\",\"label\":\"Mixed Session\",\"count\":")
            var mixed_str = underlayer_core::int_to_string(due_items.size() as i64)
            body.append_view(mixed_str.to_view())
            body.append_view(",\"estimated_minutes\":")
            var est_mixed = underlayer_core::int_to_string(((new_count * 2 + review_count * 1) / 2) as i64)
            body.append_view(est_mixed.to_view())
            body.append_view("}")
        }
        body.append_view("]}")
        return send_json_str(&body)
    }

    // 1.2.27: Session recommendations — suggest time of day based on past performance
    public func handle_session_time_recommendation(db : *DbClient, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) { learner_id = string("demo") }
        var sessions = underlayer_repository::get_learner_sessions(db, &learner_id, 50)

        // Analyze which hours have best accuracy
        var hourly_accuracy : vector<f64> = vector<f64>()
        var hourly_count : vector<i64> = vector<i64>()
        var hi : size_t = 0
        while(hi < 24) {
            hourly_accuracy.push(0.0)
            hourly_count.push(0)
            hi = hi + 1
        }
        var si : size_t = 0
        while(si < sessions.size()) {
            var s = sessions.at_ref(si)
            // Approximate hour from timestamp (hour = (timestamp % 86400) / 3600)
            var hour = ((s.start_time % 86400) / 3600) as size_t
            if(hour < 24) {
                var acc : f64 = 0.0
                if(s.exercises_attempted > 0) {
                    acc = (s.exercises_correct as f64) / (s.exercises_attempted as f64)
                }
                var prev_acc = hourly_accuracy.at(hour)
                var prev_count = hourly_count.at(hour)
                hourly_accuracy.set(hour, prev_acc + acc)
                hourly_count.set(hour, prev_count + 1)
            }
            si = si + 1
        }

        // Find best hour
        var best_hour : i64 = -1
        var best_acc : f64 = 0.0
        var hi2 : size_t = 0
        while(hi2 < 24) {
            var cnt = hourly_count.at(hi2)
            if(cnt > 0) {
                var avg = hourly_accuracy.at(hi2) / (cnt as f64)
                if(avg > best_acc) {
                    best_acc = avg
                    best_hour = hi2 as i64
                }
            }
            hi2 = hi2 + 1
        }

        var body = string("{\"best_hour\":")
        var bh_out = underlayer_core::int_to_string(best_hour)
        body.append_string(&bh_out)
        body.append_view(",\"best_accuracy\":")
        var ba_out = underlayer_learning::f64_to_string(best_acc)
        body.append_string(&ba_out)
        body.append_view(",\"suggestion\":\"")
        if(best_hour >= 0) {
            if(best_hour < 12) { body.append_view("Morning learner") }
            else if(best_hour < 17) { body.append_view("Afternoon learner") }
            else { body.append_view("Evening learner") }
        } else {
            body.append_view("Complete more sessions to get personalized recommendations")
        }
        body.append_view("\"}")
        return send_json_str(&body)
    }

}
