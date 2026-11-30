// underlayer_web — Navigation handlers (7.1.2, 7.1.3, 7.1.5).
using std::string
using std::string_view
using underlayer_db::DbClient

public namespace underlayer_web {

    // P2 7.1.13/7.1.15: Nav status — course progress + due review count for the navbar
    // WHY THIS NEEDS courses_dir AND A course_id NOW, and it is the second
    // place this exact bug lived.  The bar this feeds is drawn by the 34
    // course landing pages' nav, and it was pinned to elf with a hardcoded 24
    // concepts -- so on /courses/rvasm, a course with a different concept
    // count, the bar was showing the ELF learner's progress.  And `started`
    // counted `attempts > 0`, which only an ANSWERED exercise sets; reading
    // three lessons in a row moved it by zero.  Both fixed: the course comes
    // from the query string the landing page already knows how to send, the
    // total comes from the manifest, and "started" means the platform has a
    // record of the learner being there, which a read now creates.
    public func handle_nav_status(db : *DbClient, courses_dir : &string, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            learner_id = string("demo")
        }
        var course_id = progress_course_id(req)

        var states = underlayer_repository::get_all_concept_states(db, &learner_id, &course_id)
        var cov = underlayer_learning::compute_course_coverage(&course_id, &states, manifest_concept_total(courses_dir, &course_id))
        // UI-5-05: the nav badge and the review page must print the same
        // number. This is the shared FSRS-filtered definition, not a raw
        // next_review row count.
        var due_count = count_due_reviews(db, &learner_id, &course_id)

        var body = string("{\"course_id\":\"")
        body.append_string(&course_id)
        body.append_view("\",\"concepts_started\":")
        body.append_string(&underlayer_core::int_to_string(cov.concepts_started as i64))
        body.append_view(",\"concepts_total\":")
        body.append_string(&underlayer_core::int_to_string(cov.concepts_total as i64))
        body.append_view(",\"concepts_mastered\":")
        body.append_string(&underlayer_core::int_to_string(cov.concepts_mastered as i64))
        body.append_view(",\"progress_pct\":")
        body.append_string(&underlayer_core::int_to_string(cov.progress_percentage as i64))
        body.append_view(",\"mastery_pct\":")
        body.append_string(&underlayer_core::int_to_string(cov.mastery_percentage as i64))
        body.append_view(",\"due_reviews\":")
        body.append_string(&underlayer_core::int_to_string(due_count as i64))
        body.append_view("}")
        return send_json_str(&body)
    }

    // GET /api/navigation/:courseId/:conceptId — returns sidebar, prev/next, breadcrumbs
    public func handle_navigation(courses_dir : &string, course_id : &string_view, concept_id : &string_view, req : &http::Request) : http::Response {
        var cid = sv_to_string(course_id)
        var concept = sv_to_string(concept_id)
        var course = underlayer_repository::load_course(courses_dir, &cid)
        if(course.id.size() == 0) {
            var err_msg = string("course not found")
            return send_error(404u, &err_msg)
        }

        var body = std::string("{\"course_id\":\"")
        var cid_esc = underlayer_core::json_escape(&cid.to_view())
        body.append_view(cid_esc.to_view())
        body.append_view("\",\"course_title\":\"")
        var ct_esc = underlayer_core::json_escape(&course.title.to_view())
        body.append_view(ct_esc.to_view())

        // 7.1.2: Module sidebar — modules with their concepts
        body.append_view("\",\"modules\":[")
        var mi : size_t = 0
        while(mi < course.modules.size()) {
            var mod = course.modules.at_ref(mi)
            if(mi > 0) { body.append(',') }
            body.append_view("{\"id\":\"")
            var mid_esc = underlayer_core::json_escape(&mod.id.to_view())
            body.append_view(mid_esc.to_view())
            body.append_view("\",\"title\":\"")
            var mtitle_esc = underlayer_core::json_escape(&mod.title.to_view())
            body.append_view(mtitle_esc.to_view())
            body.append_view("\",\"order\":")
            var morder = underlayer_core::int_to_string(mod.order as i64)
            body.append_view(morder.to_view())
            body.append_view(",\"concepts\":[")
            // Find concepts in this module
            var first_concept = true
            var ci : size_t = 0
            while(ci < course.concepts.size()) {
                var cref = course.concepts.at_ref(ci)
                if(cref.module_id.equals(&mod.id)) {
                    if(!first_concept) { body.append(',') }
                    first_concept = false
                    body.append_view("{\"id\":\"")
                    var cid2_esc = underlayer_core::json_escape(&cref.id.to_view())
                    body.append_view(cid2_esc.to_view())
                    body.append_view("\",\"title\":\"")
                    var ctitle_esc = underlayer_core::json_escape(&cref.title.to_view())
                    body.append_view(ctitle_esc.to_view())
                    body.append_view("\"}")
                }
                ci = ci + 1
            }
            body.append_view("]}")
            mi = mi + 1
        }
        body.append_view("]")

        // 7.1.5: Breadcrumbs — find module for current concept
        var current_module_id = string()
        var current_module_title = string()
        var current_concept_title = string()
        var ci : size_t = 0
        while(ci < course.concepts.size()) {
            var cref = course.concepts.at_ref(ci)
            if(cref.id.equals(&concept)) {
                current_module_id = cref.module_id.copy()
                current_concept_title = cref.title.copy()
            }
            ci = ci + 1
        }
        var mi2 : size_t = 0
        while(mi2 < course.modules.size()) {
            var mod2 = course.modules.at_ref(mi2)
            if(mod2.id.equals(&current_module_id)) {
                current_module_title = mod2.title.copy()
            }
            mi2 = mi2 + 1
        }
        body.append_view(",\"breadcrumbs\":[")
        body.append_view("{\"label\":\"Home\",\"url\":\"/\"}")
        body.append_view(",{\"label\":\"")
        var ct2_esc = underlayer_core::json_escape(&course.title.to_view())
        body.append_view(ct2_esc.to_view())
        body.append_view("\",\"url\":\"/courses/")
        body.append_view(cid_esc.to_view())
        body.append_view("\"}")
        if(current_module_title.size() > 0) {
            body.append_view(",{\"label\":\"")
            var mt_esc = underlayer_core::json_escape(&current_module_title.to_view())
            body.append_view(mt_esc.to_view())
            body.append_view("\"}")
        }
        if(current_concept_title.size() > 0) {
            body.append_view(",{\"label\":\"")
            var cct_esc = underlayer_core::json_escape(&current_concept_title.to_view())
            body.append_view(cct_esc.to_view())
            body.append_view("\"}")
        }
        body.append_view("]")

        // 7.1.3: Prev/Next concept
        var prev_id = string()
        var prev_title = string()
        var next_id = string()
        var next_title = string()
        var found_current = false
        var ci2 : size_t = 0
        while(ci2 < course.concepts.size()) {
            var cref = course.concepts.at_ref(ci2)
            if(cref.id.equals(&concept)) {
                found_current = true
            } else if(!found_current) {
                prev_id = cref.id.copy()
                prev_title = cref.title.copy()
            } else if(next_id.size() == 0) {
                next_id = cref.id.copy()
                next_title = cref.title.copy()
            }
            ci2 = ci2 + 1
        }
        body.append_view(",\"prev\":")
        if(prev_id.size() > 0) {
            body.append_view("{\"id\":\"")
            var pid_esc = underlayer_core::json_escape(&prev_id.to_view())
            body.append_view(pid_esc.to_view())
            body.append_view("\",\"title\":\"")
            var pt_esc = underlayer_core::json_escape(&prev_title.to_view())
            body.append_view(pt_esc.to_view())
            body.append_view("\"}")
        } else {
            body.append_view("null")
        }
        body.append_view(",\"next\":")
        if(next_id.size() > 0) {
            body.append_view("{\"id\":\"")
            var nid_esc = underlayer_core::json_escape(&next_id.to_view())
            body.append_view(nid_esc.to_view())
            body.append_view("\",\"title\":\"")
            var nt_esc = underlayer_core::json_escape(&next_title.to_view())
            body.append_view(nt_esc.to_view())
            body.append_view("\"}")
        } else {
            body.append_view("null")
        }

        body.append_view("}")
        return send_json_str(&body)
    }


}
