---
title: "Recall: spaced repetition with FSRS (fsrs_ruby)"
tags: [recall, rails, decisions, fsrs, spaced-repetition]
---

# Recall: spaced repetition with FSRS

Signed-in users rate cards on the learn page (Again, Hard, Good, Easy) and FSRS-6 decides when each card returns.
It replaced SM-2 code that no page used. Guests, and anyone who opens the page with `?page=`, browse in pile order.

## Why the fsrs_ruby gem

- `fsrs` 0.9.2 (open-spaced-repetition/rb-fsrs) implements an older, 17-parameter FSRS. It counts elapsed seconds as
  days when given `Time` or `ActiveSupport::TimeWithZone`: intervals became 0, 2, 91, 2093 days instead of 0, 2, 7, 21.
- `fsrs_ruby` 1.0.0 implements FSRS-6, handles Rails times and has no dependencies. Over 3,533 simulated reviews its
  memory values and states matched ts-fsrs 5.4.2; 37 intervals differed, by at most 2 days.
- Risk: one author and three commits, written with AI assistance. The gem is therefore pinned, used only in
  `FsrsScheduler`, and tested against ts-fsrs results in `test/fixtures/files/fsrs_reference.json`.

## How it works

- `FsrsScheduler`: standard FSRS-6 weights, 90% retention, learning steps of
  1 and 10 minutes, relearning step of 10 minutes. `FsrsScheduler.for(user)`
  uses the user's `UserPreference#fsrs_weights` when set; nil means the
  standard defaults. Users can override the 21 weights (comma-separated) in
  their account settings; blank resets to standard.
- `StudyQueue`: due cards, then new cards by position, then learning cards due within 20 minutes.
- New cards are limited per pile and day (`UserPreference#cards_per_session`, default 20). Users can change the
  limit in their account settings, and the finished page offers more new cards for those who want them.
- `CategoryQueue` (`/categories/:id/learn`): due cards of all piles in a category, then new cards at random. FSRS plans
  each card on its own, so mixing piles does not disturb the schedule. The daily limit counts new cards in the category
  as a whole, whether they were started here or in a pile.
- `PracticeDeck` (`/categories/:id/practice`, also for guests): every published card at random, nothing saved. Kept apart
  because rating cards long before they are due teaches FSRS little. The order comes from a seed in the address.
- `ReviewQueue` (`/review`): due cards across all piles, never new ones. Used by the profile page.
- `LearningOverview`: the private "My learning" part of the profile page. A pile's percentage is the average FSRS recall
  chance of its rated cards. FSRS counts whole days, so a card whose last answer was Again counts as 0 until it is
  answered correctly; otherwise a card forgotten today would look perfectly remembered.
- `user_learnings` holds the latest state. `card_reviews` logs every rating,
  so parameters can later be fitted to a user automatically or the schedule
  recalculated with another algorithm. Users can also set their own weights
  on the account page, and `FitFsrsParametersJob` refits them weekly
  (`FsrsParameterFitter`, Nelder-Mead on the replayed history's log-loss)
  once a user has at least 500 reviews and the fit beats the defaults.
- The rating form carries `times_studied`, so a form that is sent twice counts once.
