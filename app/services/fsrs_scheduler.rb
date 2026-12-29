# frozen_string_literal: true

# The only place that talks to the fsrs_ruby gem, so the gem can be replaced without touching the rest of the app.
# Turns a UserLearning and a rating into the next memory state and review time (FSRS-6, default parameters).
class FsrsScheduler
  LEARNING_STEPS = %w[1m 10m].freeze
  RELEARNING_STEPS = %w[10m].freeze
  REQUEST_RETENTION = 0.9
  DEFAULT_WEIGHTS = FsrsRuby::Constants::DEFAULT_WEIGHTS.freeze

  # The scheduler for a user: their custom weights when set, otherwise the standard FSRS-6 defaults.
  def self.for(user)
    new(weights: user&.user_preference&.fsrs_weights)
  end

  def initialize(weights: nil)
    @fsrs = FsrsRuby.new(
      learning_steps: LEARNING_STEPS,
      relearning_steps: RELEARNING_STEPS,
      request_retention: REQUEST_RETENTION,
      w: weights || DEFAULT_WEIGHTS
    )
  end

  # When the card would come back, for each rating.
  def due_times(learning, at: Time.current)
    @fsrs.repeat(fsrs_card(learning, at), at).transform_values { |item| item.card.due }
  end

  # The UserLearning attributes after the review, and the days since the previous one.
  def review(learning, rating, at: Time.current)
    item = @fsrs.next(fsrs_card(learning, at), at, rating)
    card = item.card

    {
      attributes: {
        state: card.state,
        stability: card.stability,
        difficulty: card.difficulty,
        learning_step: card.learning_steps,
        scheduled_days: card.scheduled_days,
        lapses: card.lapses,
        next_review_at: card.due,
      },
      elapsed_days: item.log.elapsed_days,
    }
  end

  # The chance, from 0 to 1, that the user remembers the card at the given time.
  def recall_probability(learning, at: Time.current)
    @fsrs.get_retrievability(fsrs_card(learning, at), at, format: false)
  end

  # Replays one card's review history with these weights and returns
  # [log-loss, number of scored reviews]. The first review only seeds the
  # memory state; every later review is scored on the retrievability the
  # weights predicted for it. FsrsParameterFitter minimizes this loss.
  def replay_loss(reviews)
    card = FsrsRuby.create_empty_card(reviews.first.reviewed_at)
    loss = 0.0
    scored = 0

    reviews.each_with_index do |review, index|
      if index.positive?
        recall = @fsrs.get_retrievability(card, review.reviewed_at, format: false).clamp(1e-7, 1.0 - 1e-7)
        remembered = review.rating > UserLearning::RATINGS[:again] ? 1.0 : 0.0
        loss += -(remembered * Math.log(recall) + (1.0 - remembered) * Math.log(1.0 - recall))
        scored += 1
      end
      card = @fsrs.next(card, review.reviewed_at, review.rating).card
    end

    [ loss, scored ]
  end

  private

  def fsrs_card(learning, at)
    return FsrsRuby.create_empty_card(at) if learning.state_unseen?

    FsrsRuby::Card.new(
      due: learning.next_review_at,
      stability: learning.stability,
      difficulty: learning.difficulty,
      scheduled_days: learning.scheduled_days,
      learning_steps: learning.learning_step,
      reps: learning.times_studied,
      lapses: learning.lapses,
      state: UserLearning.states.fetch(learning.state),
      last_review: learning.last_learned_at
    )
  end
end
