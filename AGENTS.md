## Getting Better Simulator reviews

For iteration reviews, run `Tests/review.sh [simulator-udid]` and leave **Getting Better** open on the changed screen. Use `REVIEW_TAB=plan` to open My Plan directly. Simulator builds automatically open a persistent local sample journal in the regular app. Install in place to preserve edits. Keep automated tests in isolated vaults.

For this user's local iPhone previews, build with `SWIFT_ACTIVE_COMPILATION_CONDITIONS="LOCAL_ONLY GB_PHONE_REVIEW"` and the existing app ID. This opens the persistent GBReview journal on every launch. Use the normal build without GB_PHONE_REVIEW for personal data or distribution.
