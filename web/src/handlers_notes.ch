// underlayer_web — Notes API handlers.
using std::string
using std::string_view
using underlayer_db::DbClient

public namespace underlayer_web {

    // Notes are free text and may contain quotes, backslashes or newlines.
    // Append them through the JSON escaper so a note can never break the
    // response document (the same class of defect as the study-plan list in
    // UI-4-02). Additive only; the shape of the JSON is unchanged.
    private func append_jstring(out : &mut std::string, s : &std::string) {
        var v = s.to_view()
        var escaped = underlayer_core::json_escape(&v)
        out.append_view(escaped.to_view())
    }

    // POST /api/notes — Create a note
    public func handle_create_note(db : *DbClient, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        } else {
            var body_str = read_body(req)
            if(body_str.size() == 0) {
                var err = string("empty request body")
                return send_error(400u, &err)
            } else {
                var parse_result = json::parse(body_str.to_view())
                if(parse_result is std::Result.Err) {
                    var err = string("invalid JSON")
                    return send_error(400u, &err)
                } else {
                    var Ok(parsed) = parse_result else unsafe { unreachable }
                    var concept_id = json_get_str(&parsed, "concept_id")
                    var course_id = json_get_str(&parsed, "course_id")
                    var content = json_get_str(&parsed, "content")
                    var section_ref = json_get_str(&parsed, "section_ref")
                    if(concept_id.size() == 0) {
                        var err = string("concept_id is required")
                        return send_error(400u, &err)
                    } else {
                        if(content.size() == 0) {
                            var err = string("content is required")
                            return send_error(400u, &err)
                        } else {
                            var note_id = underlayer_repository::create_note(db, &learner_id, &concept_id, &course_id, &content, &section_ref)
                            var resp = string("{\"ok\":true,\"id\":\"")
                            resp.append_string(&note_id)
                            resp.append_view("\"}")
                            return send_json_str(&resp)
                        }
                    }
                }
            }
        }
    }

    // PUT /api/notes/:id — Update a note.
    //
    // THE learner_id IS NO LONGER DECORATION.  This handler resolved
    // `auth_get_learner_id`, checked it was non-empty, and then handed the
    // repository only the note id: `update_note(db, note_id, &content)`, whose
    // WHERE clause was `id = '...'`.  So the check said "you are somebody" and
    // then acted as anybody.  Any authenticated learner could rewrite any note
    // on the platform.  The repository now filters on learner_id and returns
    // how many rows it touched, and zero is a 404.
    public func handle_update_note(db : *DbClient, note_id : &string, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        } else {
            var body_str = read_body(req)
            if(body_str.size() == 0) {
                var err = string("empty request body")
                return send_error(400u, &err)
            } else {
                var parse_result = json::parse(body_str.to_view())
                if(parse_result is std::Result.Err) {
                    var err = string("invalid JSON")
                    return send_error(400u, &err)
                } else {
                    var Ok(parsed) = parse_result else unsafe { unreachable }
                    var content = json_get_str(&parsed, "content")
                    if(content.size() == 0) {
                        var err = string("content is required")
                        return send_error(400u, &err)
                    } else {
                        var touched = underlayer_repository::update_note(db, &learner_id, note_id, &content)
                        if(touched <= 0) {
                            // One answer for "not yours" and "not there": the
                            // endpoint must not be an oracle that tells a caller
                            // which note ids are real.
                            var gone = string("note not found")
                            return send_error(404u, &gone)
                        } else {
                            var resp = string("{\"ok\":true}")
                            return send_json_str(&resp)
                        }
                    }
                }
            }
        }
    }

    // DELETE /api/notes/:id — Delete a note.  Same defect, same fix: the
    // previous DELETE was `DELETE FROM learner_notes WHERE id = '...'` with no
    // ownership predicate, so any authenticated learner could destroy any
    // note.  A note is the learner's own words about a lesson; losing it to
    // another account is not recoverable.
    public func handle_delete_note(db : *DbClient, note_id : &string, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        } else {
            var touched = underlayer_repository::delete_note(db, &learner_id, note_id)
            if(touched <= 0) {
                var gone = string("note not found")
                return send_error(404u, &gone)
            } else {
                var resp = string("{\"ok\":true}")
                return send_json_str(&resp)
            }
        }
    }

    // GET /api/notes/concept/:conceptId — Get notes for a concept
    public func handle_get_concept_notes(db : *DbClient, concept_id : &string, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        } else {
            var notes = underlayer_repository::get_notes_for_concept(db, &learner_id, concept_id)
            var resp = string("[")
            var ri : size_t = 0
            while(ri < notes.size()) {
                if(ri > 0) { resp.append_view(",") } else { }
                var n = notes.at_ref(ri)
                resp.append_view("{\"id\":\"")
                append_jstring(&mut resp, &n.id)
                resp.append_view("\",\"concept_id\":\"")
                append_jstring(&mut resp, &n.concept_id)
                resp.append_view("\",\"course_id\":\"")
                append_jstring(&mut resp, &n.course_id)
                resp.append_view("\",\"content\":\"")
                append_jstring(&mut resp, &n.content)
                resp.append_view("\",\"section_ref\":\"")
                append_jstring(&mut resp, &n.section_ref)
                resp.append_view("\",\"created_at\":")
                var created_str = underlayer_core::int_to_string(n.created_at)
                resp.append_view(created_str.to_view())
                resp.append_view(",\"updated_at\":")
                var updated_str = underlayer_core::int_to_string(n.updated_at)
                resp.append_view(updated_str.to_view())
                resp.append_view("}")
                ri = ri + 1
            }
            resp.append_view("]")
            return send_json_str(&resp)
        }
    }

    // GET /api/notes — Get all notes for the authenticated learner
    public func handle_get_notes(db : *DbClient, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        } else {
            var notes = underlayer_repository::get_all_notes(db, &learner_id)
            var resp = string("[")
            var ri : size_t = 0
            while(ri < notes.size()) {
                if(ri > 0) { resp.append_view(",") } else { }
                var n = notes.at_ref(ri)
                resp.append_view("{\"id\":\"")
                append_jstring(&mut resp, &n.id)
                resp.append_view("\",\"concept_id\":\"")
                append_jstring(&mut resp, &n.concept_id)
                resp.append_view("\",\"course_id\":\"")
                append_jstring(&mut resp, &n.course_id)
                resp.append_view("\",\"content\":\"")
                append_jstring(&mut resp, &n.content)
                resp.append_view("\",\"section_ref\":\"")
                append_jstring(&mut resp, &n.section_ref)
                resp.append_view("\",\"created_at\":")
                var created_str = underlayer_core::int_to_string(n.created_at)
                resp.append_view(created_str.to_view())
                resp.append_view(",\"updated_at\":")
                var updated_str = underlayer_core::int_to_string(n.updated_at)
                resp.append_view(updated_str.to_view())
                resp.append_view("}")
                ri = ri + 1
            }
            resp.append_view("]")
            return send_json_str(&resp)
        }
    }

    // GET /api/notes/search?q=query — Search notes
    public func handle_search_notes(db : *DbClient, req : &http::Request) : http::Response {
        var learner_id = auth_get_learner_id(db, req)
        if(learner_id.size() == 0) {
            var err = string("unauthorized")
            return send_error(401u, &err)
        } else {
            var query = string()
            var q_key = string("q")
            var qv = sv_or_empty(req.query.get(std::str.make_view(q_key.to_view())))
            if(qv.size() > 0) { query = sv_to_string(&qv) }
            if(query.size() == 0) {
                var err = string("q parameter is required")
                return send_error(400u, &err)
            } else {
                var notes = underlayer_repository::search_notes(db, &learner_id, &query)
                var resp = string("[")
                var ri : size_t = 0
                while(ri < notes.size()) {
                    if(ri > 0) { resp.append_view(",") } else { }
                    var n = notes.at_ref(ri)
                    resp.append_view("{\"id\":\"")
                    append_jstring(&mut resp, &n.id)
                    resp.append_view("\",\"concept_id\":\"")
                    append_jstring(&mut resp, &n.concept_id)
                    resp.append_view("\",\"course_id\":\"")
                    append_jstring(&mut resp, &n.course_id)
                    resp.append_view("\",\"content\":\"")
                    append_jstring(&mut resp, &n.content)
                    resp.append_view("\",\"section_ref\":\"")
                    append_jstring(&mut resp, &n.section_ref)
                    resp.append_view("\",\"created_at\":")
                    var created_str = underlayer_core::int_to_string(n.created_at)
                    resp.append_view(created_str.to_view())
                    resp.append_view(",\"updated_at\":")
                    var updated_str = underlayer_core::int_to_string(n.updated_at)
                    resp.append_view(updated_str.to_view())
                    resp.append_view("}")
                    ri = ri + 1
                }
                resp.append_view("]")
                return send_json_str(&resp)
            }
        }
    }

}
