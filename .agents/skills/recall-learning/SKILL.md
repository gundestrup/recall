---
name: recall-learning
description: Use when changing how users learn cards in the Recall Rails app — FSRS-6 spaced repetition (fsrs_ruby), ratings, due cards, study queues, daily limit of new cards, category practice, the review page, the learning overview, user_learnings and card_reviews.
---

# Recall Learning

`docs/decisions/2026-12-spaced-repetition-fsrs.md` is canonical: it explains why FSRS, why this gem, and each class. Read it first.

## Where things are

| Page | Class | Shows |
|---|---|---|
| `/categories/:c/piles/:p/learn` | `StudyQueue` | Due cards, then new cards in pile order |
| The same with `?page=`, and for guests | none (pagy) | Published cards in order, nothing saved |
| `/categories/:id/learn` | `CategoryQueue` | Due cards of all piles, then new cards at random |
| `/categories/:id/practice` | `PracticeDeck` | Every card at random, nothing saved, open to guests |
| `/review` | `ReviewQueue` | Due cards from all piles, never new ones |
| Profile page | `LearningOverview` | Weakest piles and most forgotten cards |

A rating is posted to `CardReviewsController#create`, which calls `UserLearning.record_review!`. That updates `user_learnings` (the latest state) and adds a row to `card_reviews` (the full history).

## Rules

- Only `FsrsScheduler` may use the `fsrs_ruby` gem. The gem names differ from ours (`learning_steps` is our `learning_step`, `reps` is `times_studied`, `due` is `next_review_at`).
- Use `FsrsScheduler.for(user)` so a user's custom weights apply.
  `UserPreference#fsrs_weights` holds 21 finite numbers or nil for the
  standard FSRS-6 defaults (`FsrsScheduler::DEFAULT_WEIGHTS`); users edit
  them on the account page, and blank resets to standard. The weekly
  `FitFsrsParametersJob` (`FsrsParameterFitter`, Nelder-Mead on the log-loss
  of replayed `card_reviews`) overwrites them only when the fit beats the
  defaults and the user has at least `FsrsParameterFitter::MIN_REVIEWS` reviews.
- Change a learning record only through `record_review!` or `review!`. Never write `state`, `stability` or `next_review_at` directly.
- Never delete or rewrite `card_reviews`. It is needed to fit parameters or recalculate schedules later.
- Choose cards with `ReviewQueue.learnable_cards(user, category:)`. It applies the `:learn` ability and takes only published cards.
- Practice must not save ratings.

## Gotchas

- `record_review!` returns `nil` and saves nothing when `times_studied` differs from the stored count. The form sends this number so that a double click counts once. Keep it in every rating form.
- Ratings are 1 to 4 (`UserLearning::RATINGS`). Only Again (1) counts as incorrect.
- `StudyQueue#due_count` includes learning cards due within `LEARN_AHEAD` (20 minutes). `LearningOverview#due?` repeats this rule, so change both together.
- The daily limit is `UserPreference#cards_per_session` per pile, or per category in `CategoryQueue`. It counts `card_reviews` whose state was `unseen` since midnight in the app's time zone. Users change it on the account page; `?more_new=1` lifts it.
- FSRS counts whole days, so a card answered Again today would look fully remembered. `LearningOverview#recall` therefore counts it as 0.
- Opening a pile's learn page adds 1 to `pile.popularity`. Links to it need `data-turbo-prefetch="false"`, because Turbo fetches a link when the pointer rests on it.
- A new place to rate cards needs its `return_to` value in `CardReviewsController#next_card_path`; otherwise the user lands on the pile.
- The rating buttons must stay in the order Again, Hard, Good, Easy. Keys 1-4 press them by position (`card-reveal` Stimulus controller).

## Testing

- Pass the time in instead of waiting: `StudyQueue.new(user, cards, now: time)`, `learning.review!(rating, at: time)`.
- `test/services/fsrs_scheduler_test.rb` compares with ts-fsrs results in `test/fixtures/files/fsrs_reference.json`. If it fails after a gem upgrade, the schedule has changed: do not edit the expected numbers to make it pass.
- Also run `test/services/{study_queue,category_queue,practice_deck,learning_overview}_test.rb`, `test/models/user_learning*_test.rb`, `test/controllers/{card_reviews,category_learning,reviews}_controller_test.rb`, and `test/system/{pile_learning,guest_learning}_test.rb`.
