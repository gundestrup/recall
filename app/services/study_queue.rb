# frozen_string_literal: true

# Picks what a user should study next among the given cards: cards that are due, then new cards in pile order,
# then cards in a learning step that are due within a few minutes (so a session can be finished in one go).
#
# New cards are limited per queue (a pile, or a category in CategoryQueue) and day by
# UserPreference#cards_per_session, because every new card brings reviews in the days after it.
# limit_new: false lifts the limit when the user asks for more.
class StudyQueue
  LEARN_AHEAD = 20.minutes

  def initialize(user, cards, limit_new: true, now: Time.current)
    @user = user
    @limit_new = limit_new
    @cards = cards
    @now = now
  end

  def next_card
    @next_card ||= due.first || (next_unseen if unseen_count.positive?) || learning_soon.first
  end

  def empty? = @cards.none?

  def due_count = due.count + learning_soon.count

  # New cards that may still be shown today.
  def unseen_count
    @unseen_count ||= @limit_new ? [ unseen.count, new_cards_left_today ].min : unseen.count
  end

  # New cards that wait until tomorrow because of the daily limit.
  def held_back_count = unseen.count - unseen_count

  def next_review_at
    started.minimum("user_learnings.next_review_at")
  end

  private

  def next_unseen = unseen.by_position.first

  def new_cards_left_today
    daily_limit = @user.user_preference&.cards_per_session || UserPreference.column_defaults["cards_per_session"]
    introduced = CardReview.state_unseen.where(user: @user, card: @cards, reviewed_at: @now.beginning_of_day..).count
    [ daily_limit - introduced, 0 ].max
  end

  def due
    in_review_order(started.where(user_learnings: { next_review_at: ..@now }))
  end

  def learning_soon
    in_review_order(
      started.where(user_learnings: { state: %w[learning relearning] })
             .where(UserLearning.arel_table[:next_review_at].gt(@now))
             .where(user_learnings: { next_review_at: ..(@now + LEARN_AHEAD) })
    )
  end

  def started
    @cards.joins(:user_learnings).merge(learnings)
  end

  def unseen
    @cards.where.not(id: learnings.select(:card_id))
  end

  def learnings
    UserLearning.where(user: @user).where.not(state: :unseen)
  end

  def in_review_order(cards)
    cards.order(UserLearning.arel_table[:next_review_at], :id)
  end
end
