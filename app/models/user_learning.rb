# frozen_string_literal: true

# == Schema Information
# Schema version: 20261223000000
#
# Table name: user_learnings
# Database name: primary
#
#  id              :integer          not null, primary key
#  correct_count   :integer          default(0), not null
#  difficulty      :float            default(0.0), not null
#  incorrect_count :integer          default(0), not null
#  lapses          :integer          default(0), not null
#  last_learned_at :datetime         not null
#  learning_step   :integer          default(0), not null
#  next_review_at  :datetime
#  rating          :integer          default(3), not null
#  scheduled_days  :integer          default(0), not null
#  stability       :float            default(0.0), not null
#  state           :integer          default("unseen"), not null
#  streak          :integer          default(0), not null
#  times_studied   :integer          default(0), not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  card_id         :integer          not null
#  user_id         :integer          not null
#
# Indexes
#
#  index_user_learnings_on_card_id                      (card_id)
#  index_user_learnings_on_user_id_and_card_id          (user_id,card_id) UNIQUE
#  index_user_learnings_on_user_id_and_last_learned_at  (user_id,last_learned_at)
#  index_user_learnings_on_user_id_and_next_review_at   (user_id,next_review_at)
#  index_user_learnings_on_user_id_and_rating           (user_id,rating)
#
# Foreign Keys
#
#  card_id  (card_id => cards.id)
#  user_id  (user_id => users.id)
#
# A user's progress on one card. FsrsScheduler decides when the card comes back.
class UserLearning < ApplicationRecord
  RATINGS = { again: 1, hard: 2, good: 3, easy: 4 }.with_indifferent_access.freeze
  # A card that is expected to be remembered for three weeks counts as mastered.
  MASTERED_STABILITY = 21

  # Associations
  belongs_to :user
  belongs_to :card

  # The numbers are those of FSRS.
  enum :state, { unseen: 0, learning: 1, review: 2, relearning: 3 }, prefix: true

  # Validations
  validates :user_id, uniqueness: { scope: :card_id }
  validates :rating, presence: true,
                     inclusion: { in: RATINGS.values, message: "must be between 1 and 4" }
  validates :last_learned_at, presence: true
  validates :times_studied, numericality: { greater_than_or_equal_to: 0 }
  validates :correct_count, numericality: { greater_than_or_equal_to: 0 }
  validates :incorrect_count, numericality: { greater_than_or_equal_to: 0 }
  validates :scheduled_days, numericality: { greater_than_or_equal_to: 0 }

  # Scopes for querying learning data
  scope :recent, -> { order(last_learned_at: :desc) }
  scope :difficult, -> { where(rating: RATINGS.values_at(:again, :hard)) }
  scope :easy, -> { where(rating: RATINGS[:easy]) }
  scope :due_for_review, -> { where(next_review_at: ..Time.current) }
  scope :mastered, -> { state_review.where(stability: MASTERED_STABILITY..) }

  # Records a rating from the learn page. times_studied is the count the user saw: if it has changed, the form
  # was sent twice (double click, second tab) and is ignored. Returns nil then.
  def self.record_review!(user:, card:, rating:, times_studied:)
    transaction do
      learning = find_or_initialize_by(user: user, card: card)
      learning.review!(rating) if learning.times_studied == times_studied
    end
  end

  # Instance methods

  # Saves the rating, schedules the next review and logs it.
  def review!(user_rating, at: Time.current)
    result = FsrsScheduler.for(user).review(self, user_rating, at: at)
    state_before = state
    count_answer(correct: user_rating > RATINGS[:again])
    assign_attributes(result[:attributes].merge(rating: user_rating, last_learned_at: at))

    transaction do
      save!
      CardReview.create!(
        user: user, card: card, rating: user_rating, state: state_before,
        elapsed_days: result[:elapsed_days], scheduled_days: scheduled_days, reviewed_at: at
      )
    end
    self
  end

  # Calculate success rate
  def success_rate
    total = correct_count + incorrect_count
    return 0.0 if total.zero?

    (correct_count.to_f / total * 100).round(1)
  end

  # Check if card is mastered
  def mastered?
    state_review? && stability >= MASTERED_STABILITY
  end

  private

  def count_answer(correct:)
    self.times_studied += 1
    if correct
      self.correct_count += 1
      self.streak += 1
    else
      self.incorrect_count += 1
      self.streak = 0
    end
  end
end
