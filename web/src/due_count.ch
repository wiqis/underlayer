// underlayer_web — the ONE server-side definition of "due".
//
// UI-5-05: four surfaces used four different numbers with the same label.
// /api/review/due filters by current FSRS retrievability against the learner's
// saved target retention; /api/progress.concepts_due, the dashboard tiles, the
// nav-status badge and the "due" recommendation all counted raw rows whose
// next_review had passed. After one review session the first said 1 and the
// others said 4. This helper is that definition; every surface calls it.
using std::string
using std::vector
using underlayer_db::DbClient
using underlayer_models::ReviewItem

public namespace underlayer_web {

    public func count_due_reviews(db : *DbClient, learner_id : &string, course_id : &string) : int {
        var settings = underlayer_web::load_effective_fsrs(db, learner_id)
        var limit = settings.daily_review_cap
        if(limit < 1) { limit = 20 }
        var fetch_limit = limit * 20
        if(fetch_limit > 500) { fetch_limit = 500 }

        underlayer_repository::seed_review_items(db, learner_id, course_id)
        var items = underlayer_repository::get_due_review_items(db, learner_id, course_id, fetch_limit)
        var now = underlayer_core::current_timestamp()
        var included = 0
        var i : size_t = 0
        while(i < items.size() && included < limit) {
            var item = items.at_ref(i)
            var rs = underlayer_learning::ReviewState::make()
            rs.stability = item.stability
            var elapsed_days : f64 = 0.0
            if(now > item.last_review) {
                elapsed_days = ((now - item.last_review) as f64) / 86400.0
            }
            var retrievability = underlayer_learning::fsrs_retrievability(&rs, elapsed_days)
            if(retrievability < settings.params.target_retention) {
                included = included + 1
            }
            i = i + 1
        }
        return included
    }

}
